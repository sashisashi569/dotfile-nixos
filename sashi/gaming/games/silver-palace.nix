# Silver Palace launcher via umu/Proton.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (import ../umu.nix { inherit pkgs lib; }) mkUmuGame;

  cfg = config.sashi.gaming.games.silver-palace;

  game = mkUmuGame {
    name = "silver-palace";
    title = "Silver Palace";
    exe = "${config.home.homeDirectory}/Games/silver-palace/drive_c/Program Files/SilverPalaceLauncherGlobal/Launcher.exe";
    prefix = "${config.home.homeDirectory}/Games/silver-palace";
    remapperProfile = if cfg.remapper.enable then cfg.remapper.profile else null;
  };
in
{
  options.sashi.gaming.games.silver-palace = {
    enable = lib.mkEnableOption "Silver Palace launcher via umu/Proton";
    remapper = {
      enable = lib.mkEnableOption "SC Controller Xbox remapper for Silver Palace";
      profile = lib.mkOption {
        type = lib.types.str;
        default = "XBox Controller";
        description = "SC Controller profile used when the remapper is enabled.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ game ];

    xdg.desktopEntries.silver-palace = {
      name = "Silver Palace";
      exec = "${game}/bin/silver-palace";
      icon = "applications-games";
      categories = [ "Game" ];
      terminal = false;
    };
  };
}
