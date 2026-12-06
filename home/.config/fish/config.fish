set --universal pure_symbol_prompt ◭
set -U fish_greeting

eval "$(/opt/homebrew/bin/brew shellenv)"

# Nix: home-manager packages, nix-darwin system tools, then Nix itself (ahead of Homebrew)
fish_add_path --global --prepend --move /nix/var/nix/profiles/default/bin /run/current-system/sw/bin /etc/profiles/per-user/$USER/bin

set -gx NPM_CONFIG_USERCONFIG "$HOME/.config/npm/.npmrc"

source ~/.orbstack/shell/init2.fish 2>/dev/null || :
# mise
mise activate fish --shims | source

# Aliases
alias cat='bat --paging=never'

# Apply the nix-darwin config (sudo doesn't search Nix paths, hence the full path)
abbr -a rebuild 'sudo /run/current-system/sw/bin/darwin-rebuild switch --flake ~/.local/share/chezmoi#mac'
