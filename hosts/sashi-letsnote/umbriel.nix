# sashi-letsnote's single-panel layout on top of the shared Umbriel config.
{
  config,
  pkgs,
  ...
}:

let
  noctalia = config.programs.noctalia.package;

  # EDID identity of the internal 12" 3:2 panel (Panasonic CF-QV9).  Keyed by
  # EDID rather than connector name so it survives connector renumbering.
  internalOutput = "AU Optronics 0x116D Unknown";
in
{
  xdg.configFile."umbriel/config.toml".text = ''
    ${import ../../sashi/lib/umbriel-base.nix {
      inherit noctalia;
      kitty = pkgs.kitty;
      keyboardLayout = "jp";
    }}

    # 2880x1920 on a 12" panel (~283 DPI) is unusable at scale 1.  Scale 2.0
    # gives 1440x960 logical pixels and crisp integer-scaled text.
    [output."${internalOutput}"]
    mode = "2880x1920@60"
    position = [0, 0]
    scale = 2.0

    # The touchscreen and stylus are part of the lid; keep them bound to the
    # internal panel if an external display is attached.
    [input.touch]
    map_to_output = "${internalOutput}"

    [input.tablet]
    map_to_output = "${internalOutput}"
  '';
}
