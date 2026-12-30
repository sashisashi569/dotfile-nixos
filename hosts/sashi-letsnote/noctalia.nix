# sashi-letsnote's Noctalia settings: a single top bar with battery and
# brightness widgets.  Generic shell behavior comes from
# ../../sashi/lib/noctalia-base.nix.
{ lib, ... }:

let
  base = import ../../sashi/lib/noctalia-base.nix { };
in
{
  programs.noctalia.settings = lib.recursiveUpdate base {
    location.address = "Japan,Nagoya";

    # Laptop battery life: Noctalia's idle behaviors are disabled in its
    # built-in defaults.  Turn the monitor off after 5 minutes, lock after
    # 10 minutes and suspend after 30 minutes of inactivity.
    idle = {
      behavior_order = [
        "screen-off"
        "lock"
        "lock-and-suspend"
      ];
      behavior = {
        "screen-off" = {
          action = "screen_off";
          enabled = true;
          timeout = 300.0;
        };
        lock = {
          action = "lock";
          enabled = true;
          timeout = 600.0;
        };
        "lock-and-suspend" = {
          action = "lock_and_suspend";
          enabled = true;
          timeout = 1800.0;
        };
      };
    };

    bar.default = {
      position = "top";
      thickness = 32;
      margin_ends = 0;
      background_opacity = 0.66;
      start = [
        "launcher"
        "workspaces"
        "sysmon"
      ];
      center = [ "clock" ];
      end = [
        "media"
        "tray"
        "network"
        "bluetooth"
        "volume"
        "brightness"
        "battery"
        "clipboard"
        "control-center"
      ];
    };
  };
}
