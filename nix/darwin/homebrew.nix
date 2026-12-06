{ ... }:
{
  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = false;
      upgrade = false;
      # "none" while we check the list matches reality; then "uninstall".
      # Never "zap": it also deletes app data.
      cleanup = "none";
    };

    taps = [
      "hashicorp/tap"
      "norwoodj/tap"
    ];

    # CLI tools move to nix/home/common.nix step by step; remove them here as they do.
    brews = [
      "ansible"
      "argocd"
      "automake"
      "bat"
      "biome"
      "chezmoi"
      "cilium-cli"
      "cocoapods"
      "doppler"
      "ffmpeg"
      "fish"
      "fisher"
      "gh"
      "git"
      "git-town"
      "gnupg"
      "helm"
      "norwoodj/tap/helm-docs"
      "hyperfine"
      "imagemagick"
      "jq"
      "kor"
      "kubeseal"
      "mise"
      "postgresql@18"
      "python-setuptools"
      "python@3.12"
      "redis"
      "rustup"
      "telnet"
      "hashicorp/tap/terraform"
      "uv"
      "vim"
      "watchman"
      "ykman"
      "yq"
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
