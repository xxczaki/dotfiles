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
    codex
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
    kubeseal
    kubernetes-helm
    mise
    opentofu
    rustup
    uv
    vim
    yq-go
    yubikey-manager
  ];
}
