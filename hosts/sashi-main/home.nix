# Host-specific home-manager configuration for sashi-main.
#
# Shared user configuration lives in ../../sashi/core; gaming packages and the
# per-game umu launchers live in ../../sashi/gaming.  Only the three-monitor
# Umbriel/Noctalia layout and wallpaper choices are desktop-specific.
{
  imports = [
    ./umbriel.nix
    ./noctalia.nix
  ];

  # Enable each umu/Proton game launcher individually as needed.
  sashi.gaming.games = {
    battlenet.enable = true;
    silver-palace = {
      enable = true;
      # Silver Palace only understands XInput on PC; expose the DualSense as
      # an Xbox 360 pad while this game is running.
      remapper.enable = true;
    };
    hoyoplay.enable = true;
  };
}
