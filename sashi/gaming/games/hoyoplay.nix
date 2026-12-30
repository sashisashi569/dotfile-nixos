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
  };
in
{
  options.sashi.gaming.games.hoyoplay.enable = lib.mkEnableOption "HoYoPlay launcher via umu/Proton";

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
