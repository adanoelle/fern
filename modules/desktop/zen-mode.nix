# modules/desktop/zen-mode.nix — one window at a time, centred on the wallpaper
#
# Adds a "zen" workspace ahead of the channels. Mod+Z sends the focused
# window there, floating and centred, and sends it back when pressed
# again; Mod+0 goes there without a window. Not the Zen browser
# (zen.nix).
_: {
  den.aspects.zen-mode.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      scripts = import ./_zen-mode.nix {
        inherit pkgs;
        niri = config.programs.niri.package;
        inherit (config.programs.niri.settings.layout) gaps;
      };
    in
    {
      programs.niri.settings = {
        # First in the list: "channel 0".
        workspaces."0-zen".name = "zen";

        binds = {
          "Mod+Z".action.spawn = [ (lib.getExe scripts.niri-zen) ];
          "Mod+0".action.focus-workspace = "zen";
          # Width cycling that also keeps a zen pane centred.
          "Mod+R".action = lib.mkForce { spawn = [ (lib.getExe scripts.niri-cycle-width) ]; };
        };
      };
    };
}
