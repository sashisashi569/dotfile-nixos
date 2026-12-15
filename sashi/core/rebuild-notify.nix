# Desktop notifications for new NixOS generations.  The watcher runs in the
# user session and notices when nixos-rebuild switch/boot (manual or from the
# weekly remote-upgrade service) updates /nix/var/nix/profiles/system.
#
# Clicking the notification opens the commit message(s) between the previous
# generation and the new one in kitty with less.  Generations record their
# dotfiles commit through system.configurationRevision in flake.nix.
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  stateDir = "${config.xdg.stateHome}/nixos-rebuild-notify";
  flakeRef = osConfig.sashi.autoUpgrade.flake;
  githubMatch = builtins.match "github:([^/]+)/([^/]+).*" flakeRef;
  repoUrl =
    if githubMatch != null then
      "https://github.com/${builtins.elemAt githubMatch 0}/${builtins.elemAt githubMatch 1}.git"
    else if lib.hasPrefix "git+" flakeRef then
      lib.removePrefix "git+" flakeRef
    else
      flakeRef;
  repoPath = "${config.home.homeDirectory}/Projects/dotfile-nixos";

  notifyScript = pkgs.writeShellApplication {
    name = "nixos-rebuild-notify";
    runtimeInputs = with pkgs; [
      coreutils
      systemd
      git
      libnotify
      kitty
      less
    ];
    text =
      lib.replaceStrings
        [
          "@STATE_DIR@"
          "@REPO_URL@"
          "@REPO_PATH@"
        ]
        [
          (lib.escapeShellArg stateDir)
          (lib.escapeShellArg repoUrl)
          (lib.escapeShellArg repoPath)
        ]
        (builtins.readFile ./rebuild-notify.sh);
  };
in
{
  systemd.user.services.nixos-rebuild-notify = {
    Unit = {
      Description = "Notify about new NixOS system generations";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${notifyScript}/bin/nixos-rebuild-notify watch";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services."nixos-rebuild-notify-dialog@" = {
    Unit = {
      Description = "Show the NixOS rebuild notification for generation %i";
      After = [
        "graphical-session.target"
        "noctalia.service"
      ];
      Wants = [ "noctalia.service" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${notifyScript}/bin/nixos-rebuild-notify dialog %i";
    };
  };

  systemd.user.paths.nixos-rebuild-notify = {
    Unit = {
      Description = "Watch for new NixOS system generations";
      PartOf = [ "graphical-session.target" ];
    };
    Path = {
      PathChanged = "/nix/var/nix/profiles";
      Unit = "nixos-rebuild-notify.service";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
