# Dotfiles and the oom-guard background job. Files live in ../../home.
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
  src = ../../home;

  link = path: { source = src + "/${path}"; };
  copy = path: {
    source = src + "/${path}";
    mode = "copy";
  };

  oomGuard = pkgs.writeShellScriptBin "oom-guard" (builtins.readFile ./oom-guard.sh);

  # The agent starts through this fixed path instead of a /nix/store path, so
  # macOS shows a readable name under Login Items and doesn't register a new
  # background item (and notify) every time a script changes.
  bin = name: "/run/current-system/sw/bin/${name}";
in
{
  # `darwin-version --configuration-revision` shows which commit is applied.
  system.configurationRevision = self.rev or self.dirtyRev or null;

  home-files.files = {
    ".config/fish/config.fish" = link ".config/fish/config.fish";
    ".config/git/ignore" = link ".config/git/ignore";
    ".config/mise/config.toml" = link ".config/mise/config.toml";
    # Minimum release age (supply-chain hardening), same policy as kombo's
    # scripts/harden-package-managers.bash. Its postinstall can't edit this
    # read-only link and says so; harmless while the values match.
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
      ${pkgs.gh}/bin/gh config set expiring_credentials enabled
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

  environment.systemPackages = [ oomGuard ];

  launchd.user.agents = {
    oom-guard.serviceConfig = {
      ProgramArguments = [ (bin "oom-guard") ];
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Interactive";
      StandardErrorPath = "${home}/Library/Logs/oom-guard.log";
    };
  };
}
