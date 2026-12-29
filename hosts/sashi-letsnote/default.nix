# sashi-letsnote: laptop for browsing and development.
#
# No NVIDIA module and no gaming stack.  The same Noctalia Family desktop
# (Umbriel + Noctalia + Noctalia Greeter) is used as on sashi-main.
{
  config,
  lib,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ./hardware.nix

    ../../system/boot
    ../../system/core
    ../../system/develop
    ../../system/network
    ../../system/graphics
    ../../system/desktop-environment
  ];

  networking.hostName = "sashi-letsnote";

  system.stateVersion = "26.05";

  # This Let's note has a JIS keyboard.  The shared defaults target
  # sashi-main's US keyboard, so keep the console, X11/XWayland, Umbriel
  # (in home.nix) and the greeter on the Japanese layout.
  console.keyMap = "jp106";
  services.xserver.xkb = {
    layout = "jp";
    variant = "";
  };
  services.displayManager.noctalia-greeter.settings.keyboard.layout = lib.mkForce "jp";

  # The CF-QV9 is a convertible with orientation/ambient-light sensors; expose
  # them to userspace through iio-sensor-proxy.
  hardware.sensor.iio.enable = true;

  # Intel thermal management and laptop battery/AC tuning.
  services.thermald.enable = true;
  services.tlp.enable = true;

  home-manager.users.sashi.imports = [
    ../../sashi/core
    ./home.nix
  ];
}
