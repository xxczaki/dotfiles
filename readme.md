# 🔮 xxczaki's dotfiles

> Backup of my settings and preferences

## Mac: nix-darwin

Everything is applied with one command:

```
sudo darwin-rebuild switch
```

It finds this repo through `/etc/nix-darwin/flake.nix` (a symlink the config maintains) and builds the configuration named after the Mac's LocalHostName.

- `nix/darwin/default.nix`: Nix itself, Touch ID sudo, hostname.
- `nix/darwin/homebrew.nix`: Homebrew taps, formulae and casks. Apps the work MDM installs and updates are left out on purpose (listed in the file).
- `nix/darwin/packages.nix`: CLI tools from nixpkgs.
- `nix/darwin/defaults.nix`: macOS settings.
- `nix/darwin/home.nix` + `home/`: dotfiles and per-user background jobs.
  - Most dotfiles are read-only links into the Nix store: edit them in `home/`, commit, rebuild.
  - Files apps rewrite (Claude, 1Password SSH agent, OrbStack) are writable copies. A rebuild won't overwrite one you changed; it warns instead.
  - Settings inside app-owned files (gh, Codex) are enforced key by key on every rebuild.

Only root may use the Nix daemon (`allowed-users = root`, socket folder root-only), so every Nix command needs `sudo`. This is why home-manager isn't used: its activation runs as the user and needs the daemon.

## Pi: chezmoi

`.chezmoiroot` points chezmoi at `pi/` (Linux only, apt packages in `pi/.chezmoidata/packages.yaml`).
