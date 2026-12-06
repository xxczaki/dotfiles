{
  description = "xxczaki's Mac (nix-darwin). Dotfiles stay in chezmoi.";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.11";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nix-darwin, ... }:
    {
      # Apply with: sudo darwin-rebuild switch --flake ~/.local/share/chezmoi#mac
      darwinConfigurations.mac = nix-darwin.lib.darwinSystem {
        modules = [
          ./nix/darwin/default.nix
          ./nix/darwin/packages.nix
          ./nix/darwin/homebrew.nix
          ./nix/darwin/defaults.nix
        ];
      };
    };
}
