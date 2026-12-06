# 🔮 xxczaki's dotfiles

> Backup of my settings and preferences

- **Dotfiles:** [chezmoi](https://www.chezmoi.io/). Changes flow repo → machine only: edit with `chezmoi edit`, commit and push by hand. A LaunchAgent pulls and applies every 4h and notifies about local edits instead of saving them.
- **Mac system, Homebrew, macOS settings:** [nix-darwin](https://github.com/nix-darwin/nix-darwin), in `flake.nix` and `nix/`. Apply with `sudo darwin-rebuild switch --flake ~/.local/share/chezmoi#mac`.
  - Only root may use the Nix daemon (`allowed-users = root`, socket folder root-only), so every Nix command needs `sudo`.
  - Apps the work MDM installs and updates are left out of Homebrew on purpose; see `nix/darwin/homebrew.nix`.
- **Linux (Pi):** chezmoi + apt (`.chezmoidata/packages.yaml`).
