{
  description = "xxczaki's Mac (nix-darwin): system, Homebrew, macOS settings and dotfiles";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.11";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nix-darwin, ... }:
    {
      # Apply with: sudo darwin-rebuild switch --flake ~/.local/share/chezmoi#mac
      darwinConfigurations.mac = nix-darwin.lib.darwinSystem {
        specialArgs = { inherit self; };
        modules = [
          ./nix/darwin/default.nix
          ./nix/darwin/packages.nix
          ./nix/darwin/homebrew.nix
          ./nix/darwin/defaults.nix
          ./nix/darwin/home-files.nix
          ./nix/darwin/home.nix
        ];
      };
    };
}
