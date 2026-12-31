# modules/host-fern.nix — fern workstation host aspect
#
# Composition only: roles + user layers + genuinely fern-specific
# hardware config. Anything another machine could want belongs in a
# role (modules/roles/) or a shared aspect.
{ den, inputs, ... }:
{
  den.aspects.fern = {
    includes = [
      den.aspects.boot
      den.aspects.workstation
      den.aspects.audio-studio
      den.aspects.dev-machine
      den.aspects.homelab
      den.aspects.monitoring
      den.aspects.gaming
      den.aspects.niri
      den.aspects.teams
    ];

    # Forward user layers: fern is a graphical dev machine, so its
    # users get the desktop and dev toolchain layers on top of the
    # base ada aspect. Niri is forwarded here (not from desktop-apps)
    # because its homeManager options only exist on hosts importing
    # the niri-flake NixOS module, which fern does below.
    provides.to-users.includes = [
      den.aspects.ada-desktop
      den.aspects.ada-dev
      den.aspects.niri
      # Gaps sized for desk monitors
      den.aspects.measures-desk
      # External monitors: brightness keys go through DDC/CI
      den.aspects.brightness-ddc
      # Capture tools for the garden shell's screenshot flow. Hosts that
      # forward garden.shell get them from it; fern's shell QML is
      # managed outside this flake, so it needs them here.
      den.aspects.screenshot
      # Workstation extras
      den.aspects.obs
      den.aspects.gaming-hm
      den.aspects.music
      den.aspects.gamedev
      # The Garden collection, with its daily backup
      den.aspects.garden-app
    ];

    nixos =
      { pkgs, ... }:
      {
        imports = [
          ../hosts/fern/hardware.nix
          inputs.niri.nixosModules.niri
        ];

        # Frozen at the release fern was installed with. NEVER bump this:
        # it gates stateful data migrations, not features.
        system.stateVersion = "25.11";

        # The users' Home Manager state version, frozen like the system
        # one at the release this machine was installed with.
        home-manager.sharedModules = [ { home.stateVersion = "25.11"; } ];

        # Use nixpkgs niri (avoids niri-flake fetchGit evaluation issue with Smithay)
        programs.niri.package = pkgs.niri;

        boot = {
          # Low-latency kernel for the pro-audio workstation role
          kernelPackages = pkgs.linuxPackages_zen;

          # AMD IOMMU passthrough — prevents DMA interference with USB audio
          kernelParams = [ "iommu=pt" ];

          # Super-I/O sensor chip on fern's motherboard (consumed by the
          # monitoring aspect's lm_sensors; per-machine fact lives here)
          kernelModules = [ "nct6775" ];
        };

        # USB audio device rules (fern-specific hardware)
        # NOTE: Topping DAC ID (152a:8750) is unverified — check with lsusb when connected
        services.udev.extraRules = ''
          # Audient iD24 — symlink + disable USB autosuspend
          SUBSYSTEM=="usb", ATTRS{idVendor}=="2708", ATTRS{idProduct}=="4002", \
            SYMLINK+="audio/audient_id24"
          ACTION=="add", SUBSYSTEM=="usb", ATTRS{idVendor}=="2708", ATTRS{idProduct}=="4002", \
            ATTR{power/autosuspend}="-1"

          # Topping DAC — disable USB autosuspend
          SUBSYSTEM=="usb", ATTRS{idVendor}=="152a", ATTRS{idProduct}=="8750", \
            SYMLINK+="audio/topping_dac"
          ACTION=="add", SUBSYSTEM=="usb", ATTRS{idVendor}=="152a", ATTRS{idProduct}=="8750", \
            ATTR{power/autosuspend}="-1"
        '';

        # USB audio interrupt priority tuning (musnix is imported by den.aspects.audio-studio)
        musnix.rtirq = {
          enable = true;
          nameList = "usb snd";
          prioHigh = 90;
        };

        # Prefer the studio interfaces as default devices
        services.pipewire.wireplumber.extraConfig."10-default-nodes" = {
          "monitor.alsa.rules" = [
            {
              matches = [
                { "node.nick" = "~Audient iD24*"; }
              ];
              actions.update-props = {
                "priority.session" = 2000;
              };
            }
            {
              matches = [
                { "node.nick" = "~USB-Audio - Topping*"; }
              ];
              actions.update-props = {
                "priority.session" = 2000;
              };
            }
          ];
        };

        # AMD GPU (uses Mesa/AMDGPU, no proprietary driver needed)
        hardware.graphics.enable = true;

        environment.systemPackages = with pkgs; [
          mesa-demos
          vulkan-tools
          firefox
        ];
      };
  };
}
