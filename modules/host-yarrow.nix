# modules/host-yarrow.nix — yarrow, Framework Laptop 13 Pro host aspect
#
# The portable art, game-development and playtesting machine. Like
# host-fern.nix this is composition only: roles, user layers and the
# facts that are true of this hardware alone.
{
  den,
  garden,
  inputs,
  ...
}:
{
  den.aspects.yarrow = {
    includes = [
      den.aspects.boot
      den.aspects.workstation
      den.aspects.laptop
      den.aspects.dev-machine
      den.aspects.tailscale
      den.aspects.audio-laptop
      den.aspects.gaming
      den.aspects.niri
      # A serif and a handwriting face for the art machine
      den.aspects.studio-fonts
    ];

    # No full music layer: add it when it is wanted.
    provides.to-users.includes = [
      # The desktop core, taken as its two halves instead of through
      # ada-desktop: the applications, and the whole garden shell (QML,
      # settings, screenshot tools) rather than only garden.terminal.
      # garden.shell already includes garden.terminal, and including
      # both doubles kitty's theme include. The niri aspect only
      # launches the shell; nothing else on this host brings it in.
      den.aspects.desktop-apps
      garden.shell
      den.aspects.ada-dev
      den.aspects.niri
      # A job per channel, with a plain ground for art, and zen mode
      den.aspects.channels-yarrow
      # Text sized for the 13" panel
      den.aspects.measures-laptop
      # The chrome key pointer
      den.aspects.cursor
      # Painted wallpapers: the active palette picks the painter
      den.aspects.wallpaper
      # GTK applications and Krita follow the palette too
      den.aspects.gtk-theme
      # Built-in panel: backlight keys, and suspend when idle on battery
      den.aspects.brightness-backlight
      den.aspects.idle-suspend
      # What the machine is for
      den.aspects.art
      den.aspects.reference-board
      den.aspects.color-picker
      den.aspects.garden-app
      den.aspects.gamedev
      den.aspects.game-audio
      den.aspects.gaming-hm
      # Recording playtests and process videos
      den.aspects.obs
      # The kitchen: recipes and the week's meals, on Mod+M
      den.aspects.mise-app
      # The kitchen and planning records, copied every day
      den.aspects.record-backups
    ];

    nixos =
      { lib, pkgs, ... }:
      {
        imports = [
          ../hosts/yarrow/hardware.nix
          inputs.niri.nixosModules.niri
          inputs.nixos-hardware.nixosModules.framework-intel-core-ultra-series3
        ];

        # Frozen at the release yarrow was installed with. NEVER bump this:
        # it gates stateful data migrations, not features.
        system.stateVersion = "26.11";

        # The users' Home Manager state version, frozen like the system
        # one at the release this machine was installed with.
        home-manager.sharedModules = [ { home.stateVersion = "26.11"; } ];

        # Use nixpkgs niri (avoids niri-flake fetchGit evaluation issue with Smithay)
        programs.niri.package = pkgs.niri;

        # Newest kernel: this platform's graphics, audio and power
        # support is still landing upstream.
        boot.kernelPackages = pkgs.linuxPackages_latest;

        hardware.graphics.enable = true;

        # yarrow has a GitHub key of its own, made by hand after the
        # install (book: installing-yarrow), so it needs nothing from
        # secrets/ and is not a sops recipient. To give it secrets later,
        # register its host key in .sops.yaml first, then remove this.
        sops.secrets = lib.mkForce { };

        # nixos-hardware turns the fingerprint reader on (fprintd). It
        # is used for sudo, polkit prompts and the other PAM services that
        # take the default (su, passwd, chsh, vlock, systemd-run0 …). The
        # greeter, console login and the garden lock screen (PAM service
        # "swaylock") stay password-only: at the greeter and the lock
        # screen PAM would wait on the reader before accepting a password,
        # and neither shows a prompt for it. Enrol with `fprintd-enroll`.
        security.pam.services = {
          greetd.fprintAuth = false;
          login.fprintAuth = false;
          swaylock.fprintAuth = false;
        };

        # Stop charging at 80% to spare the battery. The EC limit is
        # exposed as charge_control_end_threshold by the framework_laptop
        # module (from nixos-hardware). That module attaches the attribute
        # some time after the battery itself appears, so wait for it
        # instead of relying on a udev rule. For a full charge before a
        # trip: echo 100 | sudo tee /sys/class/power_supply/BAT1/charge_control_end_threshold
        systemd.services.battery-charge-limit = {
          description = "Limit battery charge to 80%";
          wantedBy = [ "multi-user.target" ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            threshold=/sys/class/power_supply/BAT1/charge_control_end_threshold
            for _ in $(seq 30); do
              [ -w "$threshold" ] && break
              sleep 1
            done
            echo 80 > "$threshold"
          '';
        };

        environment.systemPackages = with pkgs; [
          mesa-demos
          vulkan-tools
        ];
      };
  };
}
