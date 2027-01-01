# modules/desktop/mise-app.nix — Mise, the kitchen
#
# Mise (github:adanoelle/mise) holds recipes, a week's meals, the cooking
# sessions and the sheets printed for them. The window is the main way in;
# the `mise` command comes with it, for the backup timer and the terminal.
#
# Mod+M brings the kitchen up: it focuses the open window, or starts Mise
# if it is not running.
#
# The window does not make a record. On a new machine, run `mise init`
# once; the record is then ~/.local/share/mise/kitchen.db. The
# record-backups aspect copies it every day.
#
# The repository is private, so the `mise` input is fetched over SSH with
# the user's own GitHub key. Only a host that includes this aspect (or
# record-backups) needs it.
{ inputs, ... }:
{
  den.aspects.mise-app.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (inputs.mise.packages.${pkgs.stdenv.hostPlatform.system}) mise-app mise-cli;

      niri = lib.getExe config.programs.niri.package;

      kitchen = pkgs.writeShellApplication {
        name = "mise-kitchen";
        runtimeInputs = [ pkgs.jq ];
        text = ''
          id=$(${niri} msg -j windows 2>/dev/null \
            | jq -r 'first(.[] | select(.app_id == "mise-app") | .id) // empty' \
            || true)
          if [ -n "$id" ]; then
            exec ${niri} msg action focus-window --id "$id"
          fi
          exec ${lib.getExe mise-app} "$@"
        '';
      };
    in
    {
      # The window's package ships its own launcher entry.
      home.packages = [
        mise-app
        mise-cli
        kitchen
      ];

      programs.niri.settings.binds."Mod+M".action.spawn = [ (lib.getExe kitchen) ];
    };
}
