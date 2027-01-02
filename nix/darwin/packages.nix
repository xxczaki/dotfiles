# CLI tools from nixpkgs, installed into /etc/profiles/per-user/xxczaki/bin
# (on PATH ahead of Homebrew). Versions come from the pinned nixpkgs in
# flake.lock.
#
# Not home-manager on purpose: its activation runs as the user and needs the
# Nix daemon, which only root may use here (see default.nix).
{ pkgs, ... }:
{
  users.users.xxczaki.packages = with pkgs; [
    argocd
    automake
    bat
    biome
    cilium-cli
    # Keep codex on PATH for T3 and shells. ChatGPT supplies the signed CLI.
    (writeShellScriptBin "codex" ''
      exec /Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex "$@"
    '')
    doppler
    ffmpeg
    gh
    git
    git-town
    gnupg
    helm-docs
    hyperfine
    imagemagick
    jq
    kubernetes-helm
    # Temporary: nixpkgs builds mise with native-tls, which stops at TLS 1.2 on
    # macOS. Sigstore requires 1.3, so tools verified with GitHub attestations
    # (pnpm, uv) fail to install. Use rustls, like mise's own releases.
    # Go back to plain `mise` once nixpkgs has 2026.12.2 or newer, which always
    # uses rustls on macOS: https://github.com/jdx/mise/issues/16409
    (mise.overrideAttrs {
      cargoBuildNoDefaultFeatures = true;
      cargoBuildFeatures = [
        "rustls-native-roots"
        # The rest of mise's default features
        "self_update"
        "vfox/vendored-lua"
      ];
      # The tests compile mise a second time.
      doCheck = false;
    })
    opentofu
    rustup
    uv
    vim
    yq-go
    yubikey-manager
  ];
}
