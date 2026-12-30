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

  # TLP defaults already enable runtime PM, Wi-Fi power save, USB autosuspend
  # and audio power saving on battery.  On this machine also use TLP's
  # power-saver profile on battery and cap CPU turbo/P-states there; AC keeps
  # the performance profile with full clocks.
  services.tlp = {
    enable = true;
    settings = {
      TLP_PROFILE_BAT = "SAV";

      CPU_MAX_PERF_ON_AC = 100;
      CPU_MAX_PERF_ON_BAT = 80;
      CPU_MAX_PERF_ON_SAV = 60;

      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 1;
      CPU_BOOST_ON_SAV = 0;
    };
  };

  home-manager.users.sashi.imports = [
    ../../sashi/core
    ./home.nix
  ];
}
