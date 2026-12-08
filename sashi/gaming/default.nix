# Gaming-only home packages.  The system-side Steam/AAGL stack is enabled by
# sashi.desktop.gaming.enable in system/desktop-environment.
{ pkgs, ... }:

let
  # Backport NixOS/nixpkgs#596428.  Discord 1.0.171 removed the legacy module
  # updater and only registers the locally installed distro modules when
  # build_info.json points at them, so the nixos-unstable package fails with
  # "Cannot find module 'discord_desktop_core'".  The fix is merged upstream
  # but nixos-unstable has not picked it up yet; drop this override once it
  # does.
  discordFixed = pkgs.discord.override {
    unwrappedDiscord = pkgs.discord.unwrappedDiscord.overrideAttrs (old: {
      nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.jq ];
      postInstall = (old.postInstall or "") + ''
        for app in $out/opt/*/; do
          jq --arg root "''${app}modules" \
            '. + { disableUpdater: true, localModulesRoot: $root }' \
            "$app/resources/build_info.json" > build_info.json
          install -m444 build_info.json "$app/resources/build_info.json"
        done
      '';
    });
  };
in
{
  home.packages = with pkgs; [
    lutris
    bottles
    discordFixed
    prismlauncher
    # osu-lazer (source build) cannot submit scores or play multiplayer;
    # osu-lazer-bin is the official build with those features.
    osu-lazer-bin
  ];
}
