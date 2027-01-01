# modules/desktop/channels-yarrow.nix — yarrow's channels
#
# Same keys as the shared set (niri.nix), with one job per channel:
#
#   0 zen       one window, centred on the wallpaper (zen-mode.nix)
#   1 studio    making images, on plain grey instead of the painting
#   2 research  reading and collecting
#   3 writing   documents
#   4 music     sound
#   5 code      projects (the shared set has "system" here)
#
# An application listed under a channel opens there and takes you with
# it. Nothing is started by visiting a channel. Terminals open wherever
# you are, apart from the one at login, which opens on code. btop is a
# floating window on Mod+T.
#
# On trial here; if it works out it moves into niri.nix for every host.
{ den, inputs, ... }:
let
  inherit (inputs.niri.lib) kdl;

  # Middle grey, L* 50, with the slight warmth of the neutral palettes: a
  # ground that doesn't push the eye towards any colour.
  studioGround = "#777675";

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
      in
      {
        # niri takes a layout per workspace, but niri-flake's settings
        # have no option for it, and a workspace can only be declared
        # once. So the whole list is written here as KDL, in bar order.
        programs.niri.settings.workspaces = lib.mkForce { };
        programs.niri.config =
          map (name: kdl.leaf "workspace" name) [ "zen" ]
          ++ [
            (kdl.node "workspace" "studio" [
              (kdl.plain "layout" [ (kdl.leaf "background-color" studioGround) ])
            ])
          ]
          ++ map (name: kdl.leaf "workspace" name) [
            "research"
            "writing"
            "music"
            "code"
          ];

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
            "Mod+5".action = lib.mkForce { focus-workspace = "code"; };
            "Mod+Shift+5".action = lib.mkForce { move-window-to-workspace = "code"; };
            "Mod+T".action.spawn = [ (lib.getExe btop-toggle) ];
          };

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
                open-on-workspace = "code";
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
