set --universal pure_symbol_prompt ◭
set -U fish_greeting

eval "$(/opt/homebrew/bin/brew shellenv)"

# Nix: home-manager packages, nix-darwin system tools, then Nix itself (ahead of Homebrew)
fish_add_path --global --prepend --move /nix/var/nix/profiles/default/bin /run/current-system/sw/bin /etc/profiles/per-user/$USER/bin

set -gx NPM_CONFIG_USERCONFIG "$HOME/.config/npm/.npmrc"

source ~/.orbstack/shell/init2.fish 2>/dev/null || :
# mise: full activation, so per-project versions (.node-version, mise.toml)
# and [env] apply on cd. Homebrew's mise used to do this via a vendor_conf.d
# file; the nixpkgs mise doesn't ship one for Homebrew's fish.
mise activate fish | source

# Aliases
alias cat='bat --paging=never'

# Pulls first, so a rebuild always applies the latest merged config. Shows what
# is new before sudo asks: whatever is on main runs as root.
# The rebuild only upgrades the formulae listed in homebrew.nix, so brew upgrade
# catches up their dependencies.
# The agent machine is only updated when its script changed, because that briefly
# disconnects it from Tailscale. If the update fails, the next rebuild tries again.
function rebuild
    git -C ~/dev/dotfiles fetch
    and git -C ~/dev/dotfiles diff 'HEAD...@{upstream}'
    and git -C ~/dev/dotfiles pull --ff-only
    and sudo darwin-rebuild switch
    and brew upgrade --formula --yes
    or return

    set -l script ~/dev/dotfiles/nix/darwin/agent-machine.sh
    set -l applied ~/.local/state/agent-machine.sh
    if not cmp -s $script $applied
        agent-machine
        and mkdir -p ~/.local/state
        and cp $script $applied
    end
end
