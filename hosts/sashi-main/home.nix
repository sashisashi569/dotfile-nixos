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
    silver-palace.enable = true;
    hoyoplay.enable = true;
  };
}
