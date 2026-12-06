{ ... }:
{
  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = false;
      upgrade = false;
      # Remove formulae/casks not listed here. Never "zap": it also deletes
      # app data.
      cleanup = "uninstall";
    };

    taps = [ "hashicorp/tap" ];

    # Most CLI tools come from nixpkgs (packages.nix). What stays here:
    # - ansible: brew's is the full community bundle; nixpkgs' is ansible-core
    # - telnet: nixpkgs only has it in inetutils, which would shadow macOS
    #   ping/ifconfig/hostname
    # - terraform: unfree in nixpkgs, so not in the binary cache; HashiCorp's
    #   tap ships their official binary
    # - postgresql@18, redis: data lives in Homebrew's paths
    # - python@3.12 + setuptools: build dependencies; cocoapods: Xcode
    # - watchman: runs its own LaunchAgent; fish + fisher: login shell
    brews = [
      "ansible"
      "cocoapods"
      "fish"
      "fisher"
      "postgresql@18"
      "python-setuptools"
      "python@3.12"
      "redis"
      "telnet"
      "hashicorp/tap/terraform"
      "watchman"
    ];

    # Not listed on purpose: the work MDM installs and auto-updates these, so brew
    # must not own them (it can't upgrade root-owned copies, and cleanup would delete them).
    # If this Mac stops being managed, add them back here:
    #   1password, chatgpt, claude, google-chrome, notion, postman, raycast, slack, tableplus
    # Also MDM-provided (never were in this list): cursor, figma, grammarly, loom, rectangle
    casks = [
      "1password-cli"
      "android-studio"
      "cleanshot"
      "discord"
      "firefox"
      "gcloud-cli"
      "ghostty"
      "orbstack"
      "sf-symbols"
      "spotify"
      "stats"
      "t3-code"
      "tailscale-app"
      "wifi-explorer"
      "wifiman"
      "zoom"
      "zulu@17"
    ];
  };
}
