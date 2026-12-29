# 🔮 xxczaki's dotfiles

> My setup, declared with Nix

## macOS: [nix-darwin](https://github.com/nix-darwin/nix-darwin)

Everything is applied with one command:

```
rebuild
```

This fish function pulls the latest changes and runs `sudo darwin-rebuild switch`, which finds this repo through `/etc/nix-darwin/flake.nix` (a symlink the config maintains) and builds the configuration named after the Mac's `LocalHostName`.

- `nix/darwin/default.nix`: Nix itself, Touch ID sudo, hostname.
- `nix/darwin/homebrew.nix`: Homebrew taps, formulae and casks. Apps the work MDM installs and updates are left out on purpose.
- `nix/darwin/packages.nix`: CLI tools from nixpkgs.
- `nix/darwin/defaults.nix`: macOS settings.
- `nix/darwin/home.nix` + `home/`: dotfiles and background jobs.
  - Most dotfiles are read-only links into the Nix store: edit them in `home/`, commit, rebuild.
  - Files apps rewrite (Claude, 1Password SSH agent, OrbStack) are writable copies. A rebuild won't overwrite one you changed; it warns instead.
  - For files an app owns entirely (Codex, T3 Code), the rebuild only sets the specific options I care about and leaves the rest alone.

Only root can talk to the Nix daemon, so every Nix command needs `sudo`. That way, malware running as my user can't use a daemon bug to get root without a password prompt. It's also why there's no home-manager: it needs the daemon while running as my user.

### Coding agents

`agent-machine` creates a Linux machine in OrbStack with Docker, Claude Code, and Codex. `rebuild` runs it again whenever the script changes. Agents there have no admin rights and can't reach my files, SSH keys, or containers on the Mac. Tailscale lets them look around my homelab's cluster without changing it, and use its DNS and the Home Assistant API. They sign commits with a separate key that can't push to GitHub, and `op` there only opens a 1Password vault for development secrets. In T3 Code, I add the machine as an SSH environment named `agents`.

Kombo's development secrets come from Doppler. My own Doppler login stays on the Mac, where `agent-doppler` runs every 10 minutes and gives the machine read-only tokens that expire after 4 hours. Each one opens a single development config, and `doppler` there picks the right one by project. If a token is missing or expired, it says so and shows the last error from the Mac. The Mac's log is `~/Library/Logs/agent-doppler.log`.

### License

MIT
