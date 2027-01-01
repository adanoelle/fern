# modules/desktop/channels-yarrow.nix — yarrow's channels
#
# One job per channel, in bar order. The keys differ from the shared set
# in niri.nix:
#
#   0 zen       one window, centred on the wallpaper (zen-mode.nix)
#   1 source    projects
#   2 research  reading and collecting
#   3 writing   documents
#   4 studio    making images, on a grey version of the painting
#   5 music     sound
#
# An application listed under a channel opens there and takes you with
# it. Nothing is started by visiting a channel. Terminals open wherever
# you are, apart from the one at login, which opens on source. btop is a
# floating window on Mod+T.
#
# On trial here; if it works out it moves into niri.nix for every host.
{ den, inputs, ... }:
let
  inherit (inputs.niri.lib) kdl;

  # Mod+1 onwards. zen comes before them, on Mod+0.
  channels = [
    "source"
    "research"
    "writing"
    "studio"
    "music"
  ];
  order = [ "zen" ] ++ channels;

  apps = {
    studio = [
      { app-id = "^(org\\.kde\\.)?krita$"; }
      { app-id = "(?i)^aseprite$"; }
      { app-id = "(?i)^(org\\.inkscape\\.)?inkscape$"; }
      { app-id = "^gimp"; }
      { app-id = "^pigment$"; }
      # BeeRef has no application id of its own (reference-board.nix)
      {
        app-id = "^python3$";
        title = "BeeRef";
      }
    ];
    research = [
      { app-id = "^zen(-twilight|-beta)?$"; }
      { app-id = "^garden-desktop$"; }
      { app-id = "^org\\.pwmt\\.zathura"; }
    ];
    writing = [ { app-id = "^libreoffice"; } ];
    music = [
      { app-id = "^REAPER$"; }
      { app-id = "(?i)^furnace$"; }
    ];
  };
in
{
  den.aspects.channels-yarrow = {
    includes = [ den.aspects.zen-mode ];

    homeManager =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        # Open btop, or close it if it is already open.
        btop-toggle = pkgs.writeShellApplication {
          name = "btop-toggle";
          runtimeInputs = [
            config.programs.niri.package
            pkgs.jq
          ];
          text = ''
            id=$(niri msg -j windows | jq -r 'first(.[] | select(.app_id == "btop") | .id) // empty')
            if [ -n "$id" ]; then
              exec niri msg action close-window --id "$id"
            fi
            exec kitty --class btop -e btop
          '';
        };
        # Put the channels of a running session in order. niri reads the
        # order from its config only when it starts; a reload puts new
        # workspaces first.
        channel-order = pkgs.writeShellApplication {
          name = "channel-order";
          runtimeInputs = [ config.programs.niri.package ];
          text = ''
            if [ -z "''${NIRI_SOCKET:-}" ]; then
              for s in "''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"/niri.*.sock; do
                if NIRI_SOCKET="$s" niri msg version >/dev/null 2>&1; then
                  export NIRI_SOCKET="$s"
                  break
                fi
              done
            fi
            [ -n "''${NIRI_SOCKET:-}" ] || exit 0

            i=1
            for name in ${lib.escapeShellArgs order}; do
              niri msg action move-workspace-to-index --reference "$name" "$i" || true
              i=$((i + 1))
            done
          '';
        };
      in
      {
        home.packages = [ channel-order ];

        # Give niri a moment to reload the new config first.
        home.activation.channelOrder = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          run sh -c 'sleep 2; exec ${lib.getExe channel-order}' || true
        '';

        # The shared set names its workspaces differently, so the whole
        # list is written here, in bar order.
        programs.niri.settings.workspaces = lib.mkForce { };
        programs.niri.config = map (kdl.leaf "workspace") order;

        programs.niri.settings = {
          spawn-at-startup = lib.mkForce [
            { command = [ "xwayland-satellite" ]; }
            {
              command = [
                "${pkgs.quickshell}/bin/qs"
                "-c"
                "garden"
              ];
            }
            { command = [ "kitty" ]; }
          ];

          binds = {
            "Mod+T".action.spawn = [ (lib.getExe btop-toggle) ];
          }
          // lib.mergeAttrsList (
            lib.imap1 (i: name: {
              "Mod+${toString i}".action = lib.mkForce { focus-workspace = name; };
              "Mod+Shift+${toString i}".action = lib.mkForce { move-window-to-workspace = name; };
            }) channels
          );

          # After the shared rules: in niri the later rule wins.
          window-rules = lib.mkAfter (
            lib.mapAttrsToList (channel: matches: {
              inherit matches;
              open-on-workspace = channel;
              open-focused = true;
            }) apps
            ++ [
              {
                matches = [
                  {
                    at-startup = true;
                    app-id = "^kitty$";
                  }
                ];
                open-on-workspace = "source";
                open-focused = true;
              }
              {
                matches = [ { app-id = "^btop$"; } ];
                open-floating = true;
                default-column-width.proportion = 0.8;
                default-window-height.proportion = 0.8;
              }
            ]
          );
        };

        # Krita's own interface stays neutral whatever the desktop's
        # palette is, so nothing around the canvas is tinted. Replaces
        # the live link in gtk-theme.nix; the scheme keeps its name.
        xdg.dataFile."krita/color-schemes/Garden.colors".source = lib.mkForce (
          pkgs.runCommand "krita-neutral-dark"
            {
              nativeBuildInputs = [
                inputs.garden-shell.packages.${pkgs.stdenv.hostPlatform.system}.garden-themes
              ];
            }
            ''
              garden-themes generate --name neutral-dark --output themes \
                --palettes ${inputs.garden-shell}/_config/palettes.toml
              cp "$(find themes -path '*krita/Garden.colors')" $out
            ''
        );
      };
  };
}
