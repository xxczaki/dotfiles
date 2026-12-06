# Dotfiles and per-user background jobs. Files live in ../../home.
{
  config,
  lib,
  pkgs,
  self,
  ...
}:
let
  user = config.system.primaryUser;
  home = config.users.users.${user}.home;
  repo = "${home}/.local/share/chezmoi";
  src = ../../home;

  link = path: { source = src + "/${path}"; };
  copy = path: {
    source = src + "/${path}";
    mode = "copy";
  };

  dotfilesCheck = pkgs.writeShellScriptBin "dotfiles-check" ''
    # Every 4h: reports (never applies) repo updates, unapplied commits and
    # app-written copies that drifted from the repo. Applying needs sudo.
    export PATH=${
      lib.makeBinPath [
        pkgs.git
        pkgs.jq
      ]
    }:/usr/bin:/bin
    notify() { /usr/bin/osascript -e "display notification \"$1\" with title \"dotfiles\"" >/dev/null 2>&1 || true; }
    msgs=()

    if git -C ${repo} fetch -q origin 2>/dev/null; then
      behind=$(git -C ${repo} rev-list --count HEAD..@{u} 2>/dev/null || echo 0)
      [ "$behind" -gt 0 ] && msgs+=("$behind new commit(s) on origin. Review, pull, then rebuild.")
    else
      msgs+=("git fetch failed.")
    fi

    head=$(git -C ${repo} rev-parse HEAD)
    applied=$(jq -r '.configurationRevision // empty' /run/current-system/darwin-version.json)
    if [ -n "$applied" ] && [ "$applied" != "$head" ]; then
      msgs+=("Repo has changes that aren't applied. Run rebuild.")
    fi

    while IFS=$'\t' read -r target source; do
      cmp -s "$HOME/$target" "$source" || msgs+=("~/$target differs from the repo.")
    done < <(jq -r '.[] | select(.mode == "copy") | [.target, .source] | @tsv' /etc/home-files.json)

    [ ''${#msgs[@]} -eq 0 ] && echo "$(date '+%F %T') ok"
    for m in "''${msgs[@]}"; do echo "$(date '+%F %T') $m"; notify "$m"; done
  '';

  oomGuard = pkgs.writeShellScriptBin "oom-guard" (builtins.readFile ./oom-guard.sh);

  # Agents start through this fixed path instead of a /nix/store path, so
  # macOS shows a readable name under Login Items and doesn't register a new
  # background item (and notify) every time a script changes.
  bin = name: "/run/current-system/sw/bin/${name}";
in
{
  # Lets dotfiles-check tell whether the applied system matches the repo.
  system.configurationRevision = self.rev or self.dirtyRev or null;

  home-files.files = {
    ".config/fish/config.fish" = link ".config/fish/config.fish";
    ".config/git/ignore" = link ".config/git/ignore";
    ".config/mise/config.toml" = link ".config/mise/config.toml";
    ".config/uv/uv.toml" = link ".config/uv/uv.toml";
    ".default-npm-packages" = link ".default-npm-packages";
    ".gitconfig" = link ".gitconfig";
    ".hushlogin" = link ".hushlogin";
    ".ssh/config" = link ".ssh/config";
    ".vimrc" = link ".vimrc";
    ".zprofile" = link ".zprofile";
    "Library/Application Support/com.mitchellh.ghostty/config" =
      link "Library/Application Support/com.mitchellh.ghostty/config";

    # Apps rewrite these, so they get writable copies.
    ".claude/settings.json" = copy ".claude/settings.json";
    ".config/1Password/ssh/agent.toml" = copy ".config/1Password/ssh/agent.toml";
    ".orbstack/vmconfig.json" = copy ".orbstack/vmconfig.json";

    # npm writes auth tokens here; only make sure it exists.
    ".config/npm/.npmrc" = {
      source = pkgs.writeText "npmrc" "";
      mode = "create";
    };
  };

  home-files.enforce = {
    # Short-lived gh OAuth tokens. gh owns config.yml, so set just this key.
    gh-expiring-credentials = ''
      /opt/homebrew/bin/gh config set expiring_credentials enabled
    '';

    # Codex rewrites ~/.codex/config.toml itself; only keep its login tokens
    # in the macOS keychain instead of plaintext ~/.codex/auth.json.
    codex-keyring = ''
      f="$HOME/.codex/config.toml"
      mkdir -p "$HOME/.codex"
      [ -e "$f" ] || install -m 600 /dev/null "$f"
      tmp=$(mktemp)
      awk '
        BEGIN { line = "cli_auth_credentials_store = \"keyring\""; done = 0; intable = 0 }
        /^[[:space:]]*\[/ { if (!done) { print line; print ""; done = 1 }; intable = 1 }
        !intable && /^[[:space:]]*cli_auth_credentials_store[[:space:]]*=/ { if (!done) { print line; done = 1 }; next }
        { print }
        END { if (!done) print line }
      ' "$f" > "$tmp"
      cmp -s "$tmp" "$f" || cat "$tmp" > "$f"
      rm -f "$tmp"
    '';
  };

  environment.systemPackages = [
    dotfilesCheck
    oomGuard
  ];

  launchd.user.agents = {
    oom-guard.serviceConfig = {
      ProgramArguments = [ (bin "oom-guard") ];
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Interactive";
      StandardErrorPath = "${home}/Library/Logs/oom-guard.log";
    };

    dotfiles-check.serviceConfig = {
      ProgramArguments = [ (bin "dotfiles-check") ];
      StartInterval = 14400;
      RunAtLoad = true;
      StandardOutPath = "/tmp/dotfiles-check.log";
      StandardErrorPath = "/tmp/dotfiles-check.log";
    };
  };
}
