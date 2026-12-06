# CLI tools from nixpkgs, installed into /etc/profiles/per-user/xxczaki/bin.
# They move here from homebrew.nix one batch at a time.
#
# Not home-manager on purpose: its activation runs as the user and needs the
# Nix daemon, which only root may use here (see default.nix). Dotfiles stay
# in chezmoi.
{ pkgs, ... }:
{
  users.users.xxczaki.packages = with pkgs; [
  ];
}
