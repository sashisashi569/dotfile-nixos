# Shared helper for Nix-managed umu/Proton Windows game launchers.
{ pkgs, lib }:

let
  proton = pkgs.proton-ge;

  # Runtime libraries needed by pystray's Ayatana AppIndicator backend (the
  # Python package's propagated inputs are build-time only; GI needs the
  # typelib and library directories at runtime).
  trayPython = pkgs.python3.withPackages (ps: [ ps.pystray ]);
  trayGirPath = lib.makeSearchPath "lib/girepository-1.0" (
    map lib.getLib (
      with pkgs;
      [
        at-spi2-core
        gdk-pixbuf
        glib
        gobject-introspection
        gtk3
        harfbuzz
        libayatana-appindicator
        libdbusmenu-gtk3
        pango
      ]
    )
  );
  trayLibPath = lib.makeLibraryPath (
    with pkgs;
    [
      at-spi2-core
      gdk-pixbuf
      glib
      gobject-introspection
      gtk3
      harfbuzz
      libayatana-appindicator
      libayatana-indicator
      libdbusmenu-gtk3
      libx11
      pango
    ]
  );
in
{
  # Build a Nix-managed umu launcher for a Windows game, plus a
  # `<name>-tool` command that runs an arbitrary executable (installer,
  # winetricks, mod tool, ...) in the same Proton/prefix environment, and a
  # `<name>-stop` command that terminates the whole game session.
  #
  # `<name>` starts a transient systemd user service whose main process is a
  # supervisor: it launches umu-run and a tray icon, and stays alive while any
  # process from the session remains in the unit's cgroup.  Stopping the unit
  # (via `<name>-stop`, the tray menu, or killing the supervisor) kills the
  # whole cgroup via KillMode=control-group, so Wine/Proton children left
  # behind by a closed launcher cannot linger.
  #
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
      title ? name,
      gameId ? "umu-default",
      store ? null,
      args ? [ ],
      extraEnv ? { },
      # When set, run SC Controller's Xbox 360 remapper only for this game's
      # session, using the given SC Controller profile name.
      remapperProfile ? null,
    }:
    let
      unit = "sashi-umu-${name}.service";

      remapper =
        if remapperProfile != null then
          let
            defaultProfile = "${pkgs.sc-controller}/share/scc/default_profiles/${remapperProfile}.sccprofile";
          in
          pkgs.writeShellApplication {
            name = "${name}-remapper";
            runtimeInputs = [ pkgs.sc-controller ];
            text = ''
              profile=${lib.escapeShellArg defaultProfile}
              if [ -f "$HOME/.config/scc/profiles/${remapperProfile}.sccprofile" ]; then
                profile="$HOME/.config/scc/profiles/${remapperProfile}.sccprofile"
              elif [ -f ${lib.escapeShellArg remapperProfile} ]; then
                profile=${lib.escapeShellArg remapperProfile}
              fi
              # Keep SC Controller headless: its Wayland branch spawns an OSD
              # daemon ignoring --alone, which would keep the game cgroup alive.
              unset DISPLAY WAYLAND_DISPLAY
              exec scc-daemon --alone --foreground "$profile" start
            '';
          }
        else
          null;

      exports = ''
        export PROTONPATH="${proton.steamcompattool}"
        export WINEPREFIX="${prefix}"
        export GAMEID="''${GAMEID:-${gameId}}"
        ${lib.optionalString (store != null) ''export STORE="''${STORE:-${store}}"''}
        export UMU_RUNTIME_UPDATE="''${UMU_RUNTIME_UPDATE:-0}"
        # Use Proton's native Wayland driver by default; set
        # PROTON_ENABLE_WAYLAND=0 to fall back to XWayland.
        export PROTON_ENABLE_WAYLAND="''${PROTON_ENABLE_WAYLAND:-1}"
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (k: v: "export ${k}=${lib.escapeShellArg (toString v)}") extraEnv
        )}
      '';

      tray = pkgs.writeShellApplication {
        name = "${name}-tray";
        runtimeInputs = [
          trayPython
          pkgs.systemd
        ];
        text = ''
          export GI_TYPELIB_PATH=${lib.escapeShellArg trayGirPath}
          export LD_LIBRARY_PATH=${lib.escapeShellArg trayLibPath}"''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
          exec python3 ${lib.escapeShellArg "${./umu-tray.py}"} \
            --unit ${lib.escapeShellArg unit} \
            --id ${lib.escapeShellArg name} \
            --label ${lib.escapeShellArg title}
        '';
      };

      launch = pkgs.writeShellApplication {
        name = "${name}-launch";
        runtimeInputs = [
          pkgs.umu-launcher
          pkgs.coreutils
          pkgs.gawk
        ];
        text = ''
          ${exports}

          tray_pid=""
          remapper_pid=""

          cleanup_helpers() {
            if [ -n "$tray_pid" ]; then
              kill "$tray_pid" 2>/dev/null || true
              wait "$tray_pid" 2>/dev/null || true
              tray_pid=""
            fi
            if [ -n "$remapper_pid" ]; then
              kill "$remapper_pid" 2>/dev/null || true
              wait "$remapper_pid" 2>/dev/null || true
              remapper_pid=""
            fi
          }

          "${tray}/bin/${name}-tray" &
          tray_pid=$!

          ${lib.optionalString (remapperProfile != null) ''
            "${remapper}/bin/${name}-remapper" &
            remapper_pid=$!
          ''}

          umu-run "${exe}" ${lib.escapeShellArgs args} &
          child=$!

          status=0
          wait "$child" || status=$?

          # The launcher may have exited while the game it spawned is still
          # running.  Keep this supervisor alive while any other process stays
          # in the service cgroup; stopping the unit (or killing this process)
          # kills the whole cgroup via KillMode=control-group.
          cgroup=$(awk -F: '$1 == "0" { print $3 }' /proc/self/cgroup)
          cgroup_dir="/sys/fs/cgroup''${cgroup}"
          if [ -r "$cgroup_dir/cgroup.procs" ]; then
            while :; do
              remaining=0
              while IFS= read -r pid; do
                [ "$pid" = "$$" ] && continue
                [ -n "$tray_pid" ] && [ "$pid" = "$tray_pid" ] && continue
                [ -n "$remapper_pid" ] && [ "$pid" = "$remapper_pid" ] && continue
                remaining=1
                break
              done < "$cgroup_dir/cgroup.procs"

              [ "$remaining" -eq 0 ] && break

              sleep 2 &
              wait "$!" || true
            done
          fi

          cleanup_helpers
          exit "$status"
        '';
      };

      runner = pkgs.writeShellApplication {
        name = name;
        runtimeInputs = [ pkgs.systemd ];
        text = ''
          unit="${unit}"

          if systemctl --user is-active --quiet "$unit"; then
            echo "${name} is already running (use ${name}-stop to stop it)" >&2
            exit 0
          fi

          systemctl --user reset-failed "$unit" 2>/dev/null || true

          env_args=()
          for var in WAYLAND_DISPLAY DISPLAY XAUTHORITY XDG_SESSION_TYPE \
            XDG_CURRENT_DESKTOP XDG_RUNTIME_DIR DBUS_SESSION_BUS_ADDRESS \
            XDG_DATA_HOME LC_ALL LANG PROTON_VERB PROTON_ENABLE_WAYLAND \
            UMU_LOG GAMEID STORE UMU_RUNTIME_UPDATE; do
            if [ -n "''${!var+x}" ]; then
              env_args+=(--setenv="$var")
            fi
          done

          exec systemd-run --user --collect --unit="$unit" \
            --property=KillMode=control-group \
            --property=TimeoutStopSec=5s \
            --service-type=exec \
            "''${env_args[@]}" \
            "${launch}/bin/${name}-launch"
        '';
      };

      stop = pkgs.writeShellApplication {
        name = "${name}-stop";
        runtimeInputs = [ pkgs.systemd ];
        text = ''
          unit="${unit}"

          if ! systemctl --user is-active --quiet "$unit"; then
            echo "${name} is not running"
            exit 0
          fi

          exec systemctl --user stop "$unit"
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
        runner
        stop
        tool
      ];
    };
}
