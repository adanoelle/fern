# modules/cli/record-backups.nix — a daily copy of Mise's and Cairn's records
#
# Mise (the kitchen) and Cairn (the planning record) each keep everything
# in one SQLite file under ~/.local/share, and each has a `backup`
# command that writes a whole copy of it, named for the day, into
# `backups` beside the record. This runs both once a day.
#
# Mise comes from its own flake, the same build as the window
# (modules/desktop/mise-app.nix). Cairn is not packaged: it is built in
# its checkout with `just install`, which puts it in ~/.cargo/bin. A timer
# does nothing until both the command and the record exist, so the aspect
# is safe on a machine that has neither yet.
#
# The copies are on the same disk as the records, so they cover a
# mistake or a bad update and not a lost disk. A second copy of a day
# replaces the first; nothing is ever pruned.
{ inputs, ... }:
{
  den.aspects.record-backups.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      daily = name: command: record: {
        services."${name}-backup" = {
          Unit = {
            Description = "A whole copy of the ${name} record, named for the day";
            ConditionPathExists = [
              command
              "${config.xdg.dataHome}/${name}/${record}"
            ];
          };
          Service = {
            Type = "oneshot";
            ExecStart = "${command} backup";
          };
        };
        timers."${name}-backup" = {
          Unit.Description = "Copy the ${name} record every day";
          Timer = {
            OnCalendar = "daily";
            # A laptop asleep at midnight makes its copy when it wakes.
            Persistent = true;
          };
          Install.WantedBy = [ "timers.target" ];
        };
      };
      mise = daily "mise" (lib.getExe
        inputs.mise.packages.${pkgs.stdenv.hostPlatform.system}.mise-cli
      ) "kitchen.db";
      cairn = daily "cairn" "%h/.cargo/bin/cairn" "atelier.db";
    in
    {
      systemd.user.services = mise.services // cairn.services;
      systemd.user.timers = mise.timers // cairn.timers;
    };
}
