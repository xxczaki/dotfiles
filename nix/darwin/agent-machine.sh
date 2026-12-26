#!/bin/bash
# Creates (or updates) an isolated Linux machine for coding agents.
# Start over with: orb delete agents && agent-machine
set -euo pipefail

name=agents
orb=/Applications/OrbStack.app/Contents/MacOS/bin/orb

if ! "$orb" info "$name" >/dev/null 2>&1; then
  # No Mac files, no SSH agent, no access to the Mac over the network.
  "$orb" create --isolated --isolate-network ubuntu:noble "$name"
fi

"$orb" -m "$name" -u root tee /root/authorized_keys <"$HOME/.ssh/github.pub" >/dev/null
"$orb" -m "$name" -u root bash -s -- "$(tailscale ip -4)" "$(tailscale ip -6)" <<'ROOT'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
cd /

apt-get update -qq
apt-get install -y -qq curl ca-certificates software-properties-common >/dev/null
# Ubuntu's Git is too old to keep GitHub's expiring tokens out of its cache.
add-apt-repository -y -n ppa:git-core/ppa >/dev/null
install -d -m 755 /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
curl -fsSL https://mise.jdx.dev/gpg-key.pub -o /etc/apt/keyrings/mise.asc
curl -fsSL https://pkgs.tailscale.com/stable/ubuntu/noble.noarmor.gpg -o /etc/apt/keyrings/tailscale.gpg
curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg -o /etc/apt/keyrings/google-cloud.asc
curl -fsSL https://downloads.1password.com/linux/keys/1password.asc -o /etc/apt/keyrings/1password.asc
arch=$(dpkg --print-architecture)
cat >/etc/apt/sources.list.d/agents.list <<EOF
deb [arch=$arch signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu noble stable
deb [arch=$arch signed-by=/etc/apt/keyrings/mise.asc] https://mise.jdx.dev/deb stable main
deb [arch=$arch signed-by=/etc/apt/keyrings/tailscale.gpg] https://pkgs.tailscale.com/stable/ubuntu noble main
deb [arch=$arch signed-by=/etc/apt/keyrings/google-cloud.asc] https://packages.cloud.google.com/apt cloud-sdk main
deb [arch=$arch signed-by=/etc/apt/keyrings/1password.asc] https://downloads.1password.com/linux/debian/$arch stable main
EOF
apt-get update -qq
apt-get install -y -qq \
  build-essential python3 git jq ripgrep unzip xz-utils lsof procps \
  openssh-server netcat-openbsd nftables \
  docker-ce docker-ce-cli docker-ce-rootless-extras docker-compose-plugin \
  uidmap slirp4netns dbus-user-session mise tailscale \
  google-cloud-cli google-cloud-cli-gke-gcloud-auth-plugin 1password-cli >/dev/null

# Agents run as this user. It has no sudo, so it can't undo the firewall.
id agent >/dev/null 2>&1 || useradd -m -s /bin/bash agent
# OrbStack's own user has passwordless sudo, so nobody may switch to it.
for user in $(getent group sudo | cut -d: -f4 | tr , ' ') root; do
  passwd -q -l "$user"
done

# OrbStack's isolation still lets machines reach containers on the Mac, so
# block every private address except the resolver. Tailscale can reach
# everything but the Mac.
cat >/etc/nftables.conf <<EOF
flush ruleset
table inet agents {
  chain output {
    type filter hook output priority 0; policy accept;
    oif lo accept
    ip daddr $1 reject
    ip6 daddr $2 reject
    oifname "tailscale0" accept
    ct state established,related accept
    ip daddr 0.250.250.200 meta l4proto { tcp, udp } th dport 53 accept
    udp dport 67 accept
    ip daddr { 0.0.0.0/8, 10.0.0.0/8, 100.64.0.0/10, 169.254.0.0/16, 172.16.0.0/12, 192.168.0.0/16 } reject
    ip6 daddr fc00::/7 meta l4proto != ipv6-icmp reject
  }
}
EOF
systemctl enable -q nftables
# Restarting the firewall also clears Tailscale's own rules.
systemctl restart nftables tailscaled

# OrbStack 2.3.1 covers parts of /proc and /sys, and then rootless containers
# can't start. Clean copies that only root can open fix that.
# https://github.com/orbstack/orbstack/issues/2869
for mount in proc:rw sysfs:ro; do
  type=${mount%:*}
  cat >"/etc/systemd/system/root-$type.mount" <<EOF
[Mount]
What=$type
Where=/root/$type
Type=$type
Options=${mount#*:},nosuid,nodev,noexec
[Install]
WantedBy=local-fs.target
EOF
done
systemctl daemon-reload
systemctl enable -q root-proc.mount root-sysfs.mount
systemctl restart root-proc.mount root-sysfs.mount

# Root's Docker would give agents root. They get their own below.
systemctl disable -q --now docker.socket docker containerd

# SSH only listens inside the machine. The Mac gets in through `orb`.
cat >/etc/ssh/sshd_config.d/agents.conf <<'EOF'
ListenAddress 127.0.0.1
AllowUsers agent
PasswordAuthentication no
EOF
systemctl disable -q --now ssh.socket
systemctl enable -q ssh
systemctl restart ssh
install -d -m 700 -o agent -g agent /home/agent/.ssh
install -m 600 -o agent -g agent /root/authorized_keys /home/agent/.ssh/authorized_keys

cat >/etc/profile.d/agents.sh <<'EOF'
export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:$PATH"
export DOCKER_HOST="unix:///run/user/$(id -u)/docker.sock"
export MISE_TRUSTED_CONFIG_PATHS="$HOME"
EOF
loginctl enable-linger agent
ROOT

"$orb" -m "$name" -u agent -w /home/agent bash -ls <<'AGENT'
set -euo pipefail
export XDG_RUNTIME_DIR="/run/user/$(id -u)"

git config --global user.name 'Antoni Kępiński'
git config --global user.email '22645979+xxczaki@users.noreply.github.com'
git config --global init.defaultBranch main
git config --global pull.rebase true

# Signs commits with a key that only exists here. My main key can also push to
# GitHub, so it stays in 1Password.
[ -f ~/.ssh/signing ] || ssh-keygen -q -t ed25519 -N '' -C agents -f ~/.ssh/signing
git config --global gpg.format ssh
git config --global user.signingkey ~/.ssh/signing.pub
git config --global commit.gpgsign true

# Changes a JSON file with jq and keeps the rest of its settings.
edit_json() {
  local file=$1 tmp
  mkdir -p "$(dirname "$file")"
  [ -e "$file" ] || echo '{}' >"$file"
  tmp=$(mktemp "$file.XXXXXX")
  jq -e "$2" "$file" >"$tmp" || { rm -f "$tmp"; return 1; }
  if cmp -s "$tmp" "$file"; then rm -f "$tmp"; else mv "$tmp" "$file"; fi
}

# Lets Claude use Chrome on the Mac. T3 Code only turns this on by itself when
# Chrome is on the same machine. The compaction limit matches the Mac's.
edit_json ~/.claude/settings.json '
  .env.CLAUDE_CODE_ENABLE_CFC = "1"
  | .modelSettings["claude-opus-5-6"].autoCompactWindow = 600000
'
# Stops T3 Code from asking to compact idle threads.
edit_json ~/.t3/userdata/settings.json '.idleCompaction = "off"'

# Signs `op` in with a token that only opens the Agents vault. The token stays
# out of the environment, so other programs don't get it by default.
mkdir -p ~/.local/bin
cat >~/.local/bin/op <<'EOF'
#!/bin/sh
OP_SERVICE_ACCOUNT_TOKEN=$(cat "$HOME/.config/op/agents-token") exec /usr/bin/op "$@"
EOF
chmod 755 ~/.local/bin/op
rm -rf ~/.local/lib/op

# Tells agents what they can and can't do here. Edit it in this script, because
# every run overwrites it.
mkdir -p ~/.claude ~/.codex
tee ~/.claude/CLAUDE.md >~/.codex/AGENTS.md <<'EOF'
# This machine

`agents` is an isolated Linux machine for coding agents, running on my Mac. `nix/darwin/agent-machine.sh` in xxczaki/dotfiles sets it up (`~/dev/dotfiles` on the Mac, `~/dotfiles` here). Make lasting changes there in a PR. I apply them by running `agent-machine` on the Mac.

Do as much as you can yourself. If some steps are only possible for me, finish everything else first, then give me all of them in one list.

- **Limits:** you have no `sudo` and can't reach the Mac's files, commands, clipboard, or SSH keys. That's on purpose, so don't look for a way around it.
- **1Password:** `op` only opens the `Agents` vault, where you can read and write. Manage development secrets there yourself, and start apps with `op run --env-file=.env -- <command>`. Never print secret values.
- **Secrets only I have:** ask for them once through the private secret card and save them in the `Agents` vault. Production secrets don't belong there.
- **Other vaults:** you can't open `Homelab`, `Wicek`, or `Private`. Give me one command that does everything. My shell on the Mac is fish.
- **Homelab:** `kubectl` can read everything except Secrets. In `wicek`, `discord-bot`, and `pi-hole` you can also open a shell in pods and restart them, with some limits in `wicek`.
- **Accounts:** GitHub, Google Cloud, and Chrome act as me. Chrome is my own browser on the Mac.
EOF

dockerd-rootless-setuptool.sh install >/dev/null 2>&1
mise settings idiomatic_version_file_enable_tools=node
mise use -g -y node@lts pnpm gh npm:node-gyp kubectl claude codex
claude --version
codex --version
docker info --format 'Docker {{.ServerVersion}}, rootless'
AGENT

echo "Ready. Log in with (the ports let the browser reach Codex and gcloud):"
echo "  ssh -t -L 1455:127.0.0.1:1455 $name 'claude auth login; codex login; gh auth login -p https -w -s workflow && gh auth setup-git'"
echo "  $orb -m $name -u root tailscale up --hostname=$name --accept-routes --advertise-tags=tag:agents"
echo "  ssh $name tailscale configure kubeconfig tailscale-operator"
echo "  ssh -L 8085:localhost:8085 $name DISPLAY=:0 BROWSER=echo gcloud auth login --update-adc"
echo "  ssh $name 'umask 077; mkdir -p ~/.config/op; cat >~/.config/op/agents-token' (paste a token from: op service-account create $name --vault Agents:read_items,write_items; then press Enter and Ctrl+D)"
echo "Add this as a signing key (not an authentication key) on https://github.com/settings/ssh/new:"
"$orb" -m "$name" -u agent cat /home/agent/.ssh/signing.pub
