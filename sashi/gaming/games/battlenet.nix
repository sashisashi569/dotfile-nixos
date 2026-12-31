# Battle.net launcher via umu/Proton.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (import ../umu.nix { inherit pkgs lib; }) mkUmuGame;

  cfg = config.sashi.gaming.games.battlenet;

  game = mkUmuGame {
    name = "battlenet";
    title = "Battle.net";
    exe = "${config.home.homeDirectory}/Games/battlenet/drive_c/Program Files (x86)/Battle.net/Battle.net Launcher.exe";
    prefix = "${config.home.homeDirectory}/Games/battlenet";
    remapperProfile = if cfg.remapper.enable then cfg.remapper.profile else null;
  };
in
{
  options.sashi.gaming.games.battlenet = {
    enable = lib.mkEnableOption "Battle.net launcher via umu/Proton";
    remapper = {
      enable = lib.mkEnableOption "SC Controller Xbox remapper for Battle.net";
      profile = lib.mkOption {
        type = lib.types.str;
        default = "XBox Controller";
        description = "SC Controller profile used when the remapper is enabled.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ game ];

    xdg.desktopEntries.battlenet = {
      name = "Battle.net";
      exec = "${game}/bin/battlenet";
      icon = "applications-games";
      categories = [ "Game" ];
      terminal = false;
    };
  };
}
