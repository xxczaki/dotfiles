{ ... }:
{
  nixpkgs.hostPlatform = "aarch64-darwin";

  # nix-darwin manages Nix itself: the version comes from the pinned nixpkgs,
  # so Nix security fixes arrive with flake.lock updates.
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    # Only root may talk to the daemon (default is everyone). Every Nix
    # command then needs sudo, so a daemon bug can't be used to skip the
    # password/Touch ID prompt.
    allowed-users = [ "root" ];
  };

  # Second layer: unprivileged processes can't even open the daemon socket.
  # Re-applied on every switch.
  system.activationScripts.postActivation.text = ''
    mkdir -p /nix/var/nix/daemon-socket
    chown root:wheel /nix/var/nix/daemon-socket
    chmod 0700 /nix/var/nix/daemon-socket

    # darwin-rebuild uses /etc/nix-darwin/flake.nix by default, so plain
    # `sudo darwin-rebuild switch` finds this repo.
    mkdir -p /etc/nix-darwin
    ln -sfn /Users/xxczaki/.local/share/chezmoi/flake.nix /etc/nix-darwin/flake.nix
  '';

  system.primaryUser = "xxczaki";
  users.users.xxczaki.home = "/Users/xxczaki";

  networking.computerName = "undefined macbook pro";
  networking.hostName = "undefined-macbook-pro";
  networking.localHostName = "undefined-macbook-pro";

  time.timeZone = "Europe/Berlin";

  # Touch ID for sudo (written to /etc/pam.d/sudo_local, survives macOS updates)
  security.pam.services.sudo_local.touchIdAuth = true;

  # Don't change unless the nix-darwin changelog says to.
  system.stateVersion = 6;
}
