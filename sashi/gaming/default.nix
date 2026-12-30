# Gaming-only home packages.  Steam and the system-side runtime support are
# enabled by sashi.desktop.gaming.enable in system/desktop-environment.
{
  pkgs,
  lib,
  config,
  ...
}:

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

  proton = pkgs.proton-ge-bin;

  # Build a Nix-managed umu launcher for a Windows game, plus a
  # `<name>-tool` command that runs an arbitrary executable (installer,
  # winetricks, mod tool, ...) in the same Proton/prefix environment.
  # Running `<name>-tool` with no arguments opens a shell with the environment
  # exported.  For a new game, add an entry with the expected `exe` path,
  # create an empty prefix with `<name>-tool ""`, run the installer via
  # `<name>-tool /path/to/installer.exe`, then add the desktop entry once the
  # installed executable path is known.  The Wine prefix stays mutable under
  # ~/Games; only the runtime (Proton, umu and its environment) is declarative.
  mkUmuGame =
    {
      name,
      exe,
      prefix,
      gameId ? "umu-default",
      store ? null,
      args ? [ ],
      extraEnv ? { },
    }:
    let
      exports = ''
        export PROTONPATH="${proton.steamcompattool}"
        export WINEPREFIX="${prefix}"
        export GAMEID="''${GAMEID:-${gameId}}"
        ${lib.optionalString (store != null) ''export STORE="''${STORE:-${store}}"''}
        export UMU_RUNTIME_UPDATE="''${UMU_RUNTIME_UPDATE:-0}"
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (k: v: "export ${k}=${lib.escapeShellArg (toString v)}") extraEnv
        )}
      '';

      launch = pkgs.writeShellApplication {
        name = name;
        runtimeInputs = [ pkgs.umu-launcher ];
        text = ''
          ${exports}
          exec umu-run "${exe}" ${lib.escapeShellArgs args}
        '';
      };

      tool = pkgs.writeShellApplication {
        name = "${name}-tool";
        runtimeInputs = [ pkgs.umu-launcher ];
        text = ''
          ${exports}

          if [ "$#" -eq 0 ]; then
            echo "${name} prefix: $WINEPREFIX"
            echo "usage: ${name}-tool <exe-or-command> [args...]"
            exec ${pkgs.bashInteractive}/bin/bash
          fi

          exec umu-run "$@"
        '';
      };
    in
    pkgs.symlinkJoin {
      name = "${name}-umu";
      paths = [
        launch
        tool
      ];
    };

  homeDir = config.home.homeDirectory;

  # Neither game is in the umu database, so both use GAMEID=umu-default.
  battlenet = mkUmuGame {
    name = "battlenet";
    exe = "${homeDir}/Games/battlenet/drive_c/Program Files (x86)/Battle.net/Battle.net Launcher.exe";
    prefix = "${homeDir}/Games/battlenet";
  };

  silverPalace = mkUmuGame {
    name = "silver-palace";
    exe = "${homeDir}/Games/silver-palace/drive_c/Program Files/SilverPalaceLauncherGlobal/Launcher.exe";
    prefix = "${homeDir}/Games/silver-palace";
  };

  # Official HoYoPlay launcher (Genshin Impact, Honkai: Star Rail, ...) run
  # through umu/Proton instead of the third-party AAGL launchers.
  hoyoplay = mkUmuGame {
    name = "hoyoplay";
    exe = "${homeDir}/Games/hoyoplay/drive_c/Program Files/HoYoPlay/launcher.exe";
    prefix = "${homeDir}/Games/hoyoplay";
  };
in
{
  home.packages = with pkgs; [
    bottles
    discordFixed
    prismlauncher
    # osu-lazer (source build) cannot submit scores or play multiplayer;
    # osu-lazer-bin is the official build with those features.
    osu-lazer-bin
    battlenet
    silverPalace
    hoyoplay
  ];

  xdg.desktopEntries.battlenet = {
    name = "Battle.net";
    exec = "${battlenet}/bin/battlenet";
    icon = "applications-games";
    categories = [ "Game" ];
    terminal = false;
  };

  xdg.desktopEntries.silver-palace = {
    name = "Silver Palace";
    exec = "${silverPalace}/bin/silver-palace";
    icon = "applications-games";
    categories = [ "Game" ];
    terminal = false;
  };

  xdg.desktopEntries.hoyoplay = {
    name = "HoYoPlay";
    exec = "${hoyoplay}/bin/hoyoplay";
    icon = "applications-games";
    categories = [ "Game" ];
    terminal = false;
  };
}
