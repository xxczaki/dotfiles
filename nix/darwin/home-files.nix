# Minimal dotfile manager: puts files from ../../home into the user's home on
# every `darwin-rebuild switch`, as the user. Replaces chezmoi on the Mac.
# (home-manager can't be used: its activation needs the Nix daemon, which only
# root may use here.)
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.home-files;
  user = config.system.primaryUser;

  entries = lib.mapAttrsToList (target: f: {
    inherit target;
    inherit (f) mode;
    source = "${f.source}";
  }) cfg.files;

  manifest = pkgs.writeText "home-files.json" (builtins.toJSON entries);

  enforceScript = pkgs.writeShellScript "home-files-enforce" (
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: script: ''
        echo "home-files: enforcing ${name}" >&2
        ( ${script} ) || echo "home-files: enforcing ${name} failed" >&2
      '') cfg.enforce
    )
  );

  run = pkgs.writeShellScript "home-files" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.jq
        pkgs.coreutils
        pkgs.gawk
      ]
    }:/usr/bin:/bin:/usr/sbin:/sbin
    ${pkgs.bash}/bin/bash ${./home-files.sh} ${manifest}
    ${enforceScript}
  '';
in
{
  options.home-files = {
    files = lib.mkOption {
      default = { };
      description = "Files to place in the home directory, keyed by path relative to $HOME.";
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            source = lib.mkOption { type = lib.types.path; };
            mode = lib.mkOption {
              type = lib.types.enum [
                "link"
                "copy"
                "create"
              ];
              default = "link";
            };
          };
        }
      );
    };

    enforce = lib.mkOption {
      default = { };
      description = "Idempotent shell snippets run as the user after files are placed, for settings inside files that apps own.";
      type = lib.types.attrsOf lib.types.lines;
    };
  };

  config = {
    # Exposes the manifest so the dotfiles-check agent can compare copies.
    environment.etc."home-files.json".source = manifest;

    system.activationScripts.postActivation.text = lib.mkAfter ''
      echo "setting up home files..." >&2
      sudo -u ${user} --set-home ${run}
    '';
  };
}
