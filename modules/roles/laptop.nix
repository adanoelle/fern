# modules/roles/laptop.nix — battery-powered machine role
#
# What a laptop needs on top of the workstation role: power profiles,
# compressed swap in RAM, firmware updates and no SSH port on the
# networks it roams through. Lid-close suspend is the logind default
# and is left alone. Model quirks come from the host's nixos-hardware
# import, not from here.
#
# The session side (backlight keys, suspend when idle on battery) is in
# den.aspects.brightness-backlight and den.aspects.idle-suspend, which
# the host forwards to its users.
_: {
  den.aspects.laptop.nixos =
    { lib, ... }:
    {
      services = {
        # Balanced / power-saver / performance, switchable from the
        # session (powerprofilesctl) and by games through gamemode.
        power-profiles-daemon.enable = lib.mkDefault true;

        # Firmware updates through LVFS (`fwupdmgr update`)
        fwupd.enable = lib.mkDefault true;

        # A laptop joins networks it does not control, so sshd (enabled
        # fleet-wide in modules/users.nix) gets no firewall port here.
        # It stays reachable over the tailnet on hosts that include
        # den.aspects.tailscale, where tailscale0 is a trusted interface.
        openssh.openFirewall = lib.mkDefault false;
      };

      # No swap partition and no hibernation: zram absorbs memory
      # pressure without writing to the SSD.
      zramSwap.enable = lib.mkDefault true;
    };
}
