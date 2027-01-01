# yarrow

> yarrow is a Framework Laptop 13 Pro: the portable art,
> game-development and playtesting machine. It takes the same
> `workstation` role as fern plus a `laptop` role, runs Niri only, and
> leaves out fern's studio audio, homelab services and heavier user
> layers. Its host aspect is `den.aspects.yarrow` in
> `modules/host-yarrow.nix`.

| | |
| --- | --- |
| Topology | `den.hosts.x86_64-linux.yarrow.users.ada` (`modules/hosts.nix`) |
| Flake output | `nixosConfigurations.yarrow` |
| Status | installed 2026-12-30 |
| `system.stateVersion` | `"26.11"`; never bumped once installed |
| `home.stateVersion` | `"26.11"`, pinned in the host aspect; never bumped once installed |

## Status

Installed on 2026-12-30 by following
[Installing yarrow](installing-yarrow.md): ext4 root, no disk
encryption, zram swap only.

- `hosts/yarrow/hardware.nix` is the file generated on the machine.
- yarrow has a GitHub key of its own (`~/.ssh/github`), made by hand
  after the first login. It uses no sops secrets.

The disk is not encrypted, so a lost machine means revoking that key on
GitHub and removing the node from the tailnet.

## What the host includes

| Include | What it brings | Why here |
| --- | --- | --- |
| `boot` | systemd-boot (`modules/boot.nix`) | UEFI x86 machine |
| `workstation` (role) | `core`, `nh`, `users`, `secrets-guard`, `secrets`, `greetd`, `fonts`, `audio`, `bluetooth`, `docker` | same graphical base as [fern](fern.md) |
| `laptop` (role) | power profiles, zram swap, firmware updates, no SSH firewall port | battery-powered machine; see below |
| `dev-machine` (role) | `aws-cli` | see [Containers and cloud](../services/containers-and-cloud.md) |
| `tailscale` | Tailscale as a plain client | reach the tailnet from anywhere; the routing features stay with the [homelab](../services/homelab.md) role on fern |
| `audio-laptop` | a noise-suppressed virtual microphone and `studio-mode` | see [Audio](../services/audio.md) |
| `gaming` | Steam, Gamescope, GameMode | playtesting; see [Gaming](../services/gaming.md) |
| `niri` | the Niri session | see [Niri](../desktop/niri.md) |
| `studio-fonts` | Cormorant as the default serif, and the Reenie Beanie handwriting face | see [Gamedev and art](../gamedev/gamedev-and-art.md#studio-fonts) |

### The laptop role

`modules/roles/laptop.nix` sets four things, each with `mkDefault`:

| Option | Effect |
| --- | --- |
| `services.power-profiles-daemon.enable` | balanced / power-saver / performance, switched with `powerprofilesctl` |
| `zramSwap.enable` | compressed swap in RAM; there is no swap partition and no hibernation |
| `services.fwupd.enable` | firmware updates through LVFS (`fwupdmgr update`) |
| `services.openssh.openFirewall` | `false`: sshd gets no port on the networks the laptop joins, and stays reachable over the tailnet, where `tailscale0` is a trusted interface |

Lid-close suspend is the logind default and is not configured. Model
quirks come from the nixos-hardware import, not from the role.

## User layers it forwards

| Layer | What it brings | Why here |
| --- | --- | --- |
| `desktop-apps` | the core desktop applications | every graphical host |
| `garden.shell` | the whole garden shell: QML, settings, screenshot tools, and the terminal theming it includes | the niri aspect only launches the shell. yarrow takes these two instead of `ada-desktop`, which carries `garden.terminal` alone; including both doubles kitty's theme include |
| `ada-dev` | the `devtools` bundle (Rust, Node/TypeScript, C/C++, Python, Ada, Zig, VM host) | development machine |
| `niri` | Niri settings, keybinds, and the lock after 10 idle minutes | the host imports the niri-flake module |
| `cursor` | the chrome key pointer | see [Niri](../desktop/niri.md#pointer) |
| `wallpaper` | painted wallpapers that follow the active palette | see [Wallpaper](../desktop/wallpaper.md) |
| `gtk-theme` | GTK applications and Krita follow the palette | see [Garden](../desktop/garden.md#graphical-applications) |
| `brightness-backlight` | brightness keys through `brightnessctl` on the panel's sysfs backlight, never below 1% | built-in panel |
| `idle-suspend` | a second idle timeout: suspend after 20 minutes, only when no mains supply is online | battery; a long build on the charger is not interrupted |
| `art` | Krita, Aseprite, Inkscape, GIMP | what the machine is for; see [Gamedev and art](../gamedev/gamedev-and-art.md) |
| `reference-board` | BeeRef, a board of reference images, on `Mod+I` | same page |
| `color-picker` | pick a colour from the screen on `Mod+P` | same page |
| `garden-app` | the Garden collection app on `Mod+C` | same page |
| `gamedev` | game libraries and tools | same page |
| `game-audio` | trackers, a sound-effect tool, REAPER, `ffmpeg`, `sox` | the light audio set; same page |
| `gaming-hm` | MangoHud, ProtonUp-Qt, Lutris, Protontricks | user side of gaming |
| `obs` | OBS Studio with capture plugins | recording playtests and process videos; hardware encoding through VA-API |
| `mise-app` | Mise, the kitchen, on `Mod+M`, and the `mise` command. Run `mise init` once to make the record | where menus are planned; the repository is private and fetched with this machine's GitHub key |
| `record-backups` | a timer that copies the Mise and Cairn records every day into `backups` beside each | the records live on this machine; the copies are on the same disk, so they cover a mistake and not a lost disk |

## Channels

yarrow is trying out its own set (`modules/desktop/channels-yarrow.nix`).
`Mod+<key>` goes to a channel and `Mod+Shift+<key>` sends the focused
window there (not for zen).

| Key | Channel | For | Opens there |
| --- | ------- | --- | ----------- |
| `0` | zen | one centred window | whatever `Mod+Z` sends; see [zen mode](work-laptop.md#zen-mode) |
| `1` | source | projects | the terminal started at login |
| `2` | research | reading and collecting | Zen, Garden, Zathura |
| `3` | writing | documents | LibreOffice |
| `4` | studio | making images | Krita, Aseprite, Inkscape, GIMP, Pigment, BeeRef |
| `5` | music | sound | REAPER, Furnace |

- Opening one of these applications goes to its channel. Visiting a
  channel starts nothing. Other windows open wherever you are.
- studio shows the current painting in soft greys, its underpainting, so
  that colour is judged against neutral (see
  [Painted wallpapers](../desktop/wallpaper.md#underpainting)). Krita's interface uses the `neutral-dark` palette whatever
  the desktop's palette is.
- niri orders channels by its config only at login; a reload puts new
  ones first. `channel-order` puts a running session in order, and every
  switch runs it.
- `Mod+T` opens btop in a floating window, and closes it again.

## Hardware facts in the host aspect

| Setting | Value | Reason |
| --- | --- | --- |
| nixos-hardware module | `framework-intel-core-ultra-series3` | model quirks maintained upstream |
| `boot.kernelPackages` | `pkgs.linuxPackages_latest` | graphics, audio and power support for this platform is still landing upstream |
| `hardware.graphics.enable` | `true` | Intel graphics on Mesa |
| `sops.secrets` | empty | the machine has its own GitHub key, which can be revoked alone, so it is not a sops recipient |
| Fingerprint reader | `fprintAuth` off for `greetd`, `login` and `swaylock` | sudo, polkit and the other PAM services left at the default (`su`, `passwd`, `chsh`, `vlock` …) take a finger; the greeter, console login and the lock screen take the password only; see below |
| `battery-charge-limit` service | writes `80` to `BAT1/charge_control_end_threshold` at boot | spares the battery; see below |
| `programs.niri.package` | `pkgs.niri` | nixpkgs build, as on fern |
| System packages | `mesa-demos`, `vulkan-tools` | `glxinfo`, `vulkaninfo` |

The nixos-hardware module is where the Intel specifics come from. In
the evaluated configuration it contributes, among other things, the
`i915` module in the initrd, the `nvme.noacpi=1` kernel parameter and
fwupd. It only asks for the latest kernel when the default one is too
old; the host aspect asks for it unconditionally.

The charge limit is held by the embedded controller and exposed by the
`framework_laptop` kernel module. For a full charge before a trip,
write `100` to
`/sys/class/power_supply/BAT1/charge_control_end_threshold` as root; the
next boot returns it to 80.

`studio-mode on` forces 48 kHz and a small buffer while an audio
interface is plugged in, and `studio-mode off` releases it. It is part
of `audio-laptop`; see [Audio](../services/audio.md).

## What it deliberately leaves out

| Left out | Why | To add it |
| --- | --- | --- |
| Full `music` layer | `game-audio` is the light set a laptop can take alone; the DAWs and plugin collection can follow later | one line in `provides.to-users.includes` |
| `audio-studio` | it trades power for latency (performance governor, pinned quantum) | not for a machine on battery; use `studio-mode` |
| Fingerprint at the greeter and lock screen | nixos-hardware turns `fprintd` on, and sudo, polkit prompts and the other PAM services left at the default use it once a finger is enrolled (`fprintd-enroll`). tuigreet and the garden lock screen (PAM service `swaylock`) are left out: PAM would wait on the reader before accepting a password, and neither shows a prompt for it | remove the matching `fprintAuth = false` line in `modules/host-yarrow.nix` |
| `homelab`, `monitoring`, `teams` | fern's roles and extras | — |

## Rebuilding

Once installed: `just test`, then `just switch`, as on any NixOS host.
See [Day to day](../operations/day-to-day.md).

## Key files

| File | Purpose |
| --- | --- |
| `modules/host-yarrow.nix` | host aspect: includes, forwarded layers, hardware facts |
| `modules/roles/laptop.nix` | the laptop role |
| `modules/desktop/brightness-backlight.nix` | backlight keys |
| `modules/desktop/idle-suspend.nix` | suspend when idle on battery |
| `modules/desktop/channels-yarrow.nix` | channels, application placement, the studio ground |
| `modules/audio/audio-laptop.nix` | virtual microphone and `studio-mode` |
| `hosts/yarrow/hardware.nix` | generated hardware configuration |
