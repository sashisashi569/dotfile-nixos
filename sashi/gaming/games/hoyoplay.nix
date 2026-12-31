# Official HoYoPlay launcher (Genshin Impact, Honkai: Star Rail, ...) via
# umu/Proton, replacing the third-party AAGL launchers.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (import ../umu.nix { inherit pkgs lib; }) mkUmuGame;

  cfg = config.sashi.gaming.games.hoyoplay;

  game = mkUmuGame {
    name = "hoyoplay";
    title = "HoYoPlay";
    exe = "${config.home.homeDirectory}/Games/hoyoplay/drive_c/Program Files/HoYoPlay/launcher.exe";
    prefix = "${config.home.homeDirectory}/Games/hoyoplay";
    remapperProfile = if cfg.remapper.enable then cfg.remapper.profile else null;
  };
in
{
  options.sashi.gaming.games.hoyoplay = {
    enable = lib.mkEnableOption "HoYoPlay launcher via umu/Proton";
    remapper = {
      enable = lib.mkEnableOption "SC Controller Xbox remapper for HoYoPlay";
      profile = lib.mkOption {
        type = lib.types.str;
        default = "XBox Controller";
        description = "SC Controller profile used when the remapper is enabled.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ game ];

    xdg.desktopEntries.hoyoplay = {
      name = "HoYoPlay";
      exec = "${game}/bin/hoyoplay";
      icon = "applications-games";
      categories = [ "Game" ];
      terminal = false;
    };
  };
}
