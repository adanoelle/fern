# Installing yarrow

> A walkthrough for the first install of [yarrow](yarrow.md), the
> Framework Laptop 13 Pro. Its configuration is already in the flake.
> The install supplies the two things that are missing: the real
> `hosts/yarrow/hardware.nix`, and a GitHub key for the machine.

Choices already made: ext4, no disk encryption, no hibernation (zram
swap only), systemd-boot, no sops secrets.

The short way is the [installer USB](../operations/installer-usb.md):
`just usb` makes the stick, and `fern-install` on it runs steps 1 to 3
below:

```bash
fern-install disk /dev/nvme0n1   # check the name with lsblk; erases it
fern-install key yarrow
fern-install install yarrow
```

It insists on the `key` step, but yarrow uses no secrets, so the age key
that step prints does not have to be registered anywhere. This page is
the same steps by hand, and what to do and check afterwards.

## Before you start

- An installer stick: `just usb`, or a recent **nixos-unstable** ISO.
  The hardware is new, so an older image may not bring up Wi-Fi; a USB
  Ethernet adapter or phone tethering is the fallback.
- In the firmware setup (F2 at boot), turn **Secure Boot off**: the
  systemd-boot this configuration installs is not signed.
- `nixosConfigurations.yarrow` on `main`.

## 1. Partition and format

Check the disk name with `lsblk` first; this assumes `/dev/nvme0n1` and
**erases it**.

```bash
sudo parted /dev/nvme0n1 -- mklabel gpt
sudo parted /dev/nvme0n1 -- mkpart ESP fat32 1MiB 1GiB
sudo parted /dev/nvme0n1 -- set 1 esp on
sudo parted /dev/nvme0n1 -- mkpart primary ext4 1GiB 100%

sudo mkfs.fat -F 32 -n BOOT /dev/nvme0n1p1
sudo mkfs.ext4 -L nixos /dev/nvme0n1p2

sudo mount /dev/disk/by-label/nixos /mnt
sudo mount --mkdir -o umask=077 /dev/disk/by-label/BOOT /mnt/boot
```

The labels `nixos` and `BOOT` are the ones the placeholder
`hosts/yarrow/hardware.nix` uses.

## 2. Bring in the configuration

On yarrow, in the installer:

```bash
sudo mkdir -p /mnt/home/ada/src
sudo chown "$USER" /mnt/home/ada/src      # so git runs without sudo
git clone https://github.com/adanoelle/fern /mnt/home/ada/src/fern
cd /mnt/home/ada/src/fern

sudo nixos-generate-config --root /mnt
cp /mnt/etc/nixos/hardware-configuration.nix hosts/yarrow/hardware.nix
git add hosts/yarrow/hardware.nix
```

If the installer has no `git`, get one with `nix-shell -p git`.

The generated file replaces the placeholder. `git add` matters: a flake
only sees files git knows about. This is the one time
`hosts/yarrow/hardware.nix` is written; never edit it by hand
afterwards. Ownership of the checkout is handed to `ada` in the next
step.

## 3. Install

```bash
sudo nixos-install --flake .#yarrow
sudo nixos-enter --root /mnt -c 'passwd ada'
sudo nixos-enter --root /mnt -c 'chown -R ada:users /home/ada'
reboot
```

`nixos-install` asks for a root password at the end. `ada` has no
password in the configuration, so the `passwd` step is what makes the
first login possible.

## 4. First boot

Log in as `ada` at the greeter (Niri is the only session), connect to
Wi-Fi, and make the machine's own GitHub key:

```bash
ssh-keygen -t ed25519 -C "ada@yarrow" -f ~/.ssh/github
cat ~/.ssh/github.pub     # add at github.com, Settings, SSH and GPG keys
ssh -T git@github.com     # should greet you by name
```

`~/.ssh/github` is the name the shared SSH and git configuration
expects. That configuration also rewrites `https://github.com/` to SSH,
so nothing can be pulled from or pushed to GitHub until the key is
added.

Then commit the hardware file and finish the setup:

```bash
cd ~/src/fern
git switch -c feat/yarrow-hardware
git commit -m "feat(yarrow): add generated hardware configuration"
git push            # then open a PR for the branch

sudo tailscale up   # one-time, interactive
fwupdmgr refresh && fwupdmgr update
```

From here on, rebuild with `just test` and `just switch`; see
[Day to day](../operations/day-to-day.md).

## 5. Check the hardware

| Check | How |
| --- | --- |
| Wi-Fi, Bluetooth | connect, pair headphones |
| Graphics | `vulkaninfo --summary`, `glxinfo -B` |
| Speakers, mic, headphone jack | `pavucontrol`; the "Noise-suppressed microphone" source should be listed |
| Brightness keys | the panel dims and the garden OSD follows |
| Suspend | close the lid, reopen: lock screen, Wi-Fi returns |
| Idle | locks after 10 minutes; on battery, suspends after 20 |
| Power profiles | `powerprofilesctl list` |
| Controller | plug in or pair, then Steam → Settings → Controller |
| Steam | start once and let it update; `gamescope -- vkcube` |

If graphics, audio or Wi-Fi misbehave, the first thing to try is a newer
kernel. yarrow already takes `linuxPackages_latest`, so that means
`just update`. That bumps the nixpkgs pin every machine shares, and on
the [work laptop](work-laptop.md#day-to-day) a bump is expensive, so
plan it instead of doing it mid-install.

## Afterwards

- **Fingerprint reader**: `fprintd-enroll` enrols a finger; sudo,
  polkit prompts and most other password checks then accept it. The
  greeter, console login and the lock screen stay password-only; see [yarrow](yarrow.md#what-it-deliberately-leaves-out).
- **Recording with an interface**: `studio-mode on` forces 48 kHz and a
  128-frame buffer (`studio-mode on <frames>` for another size);
  `studio-mode off` returns to the defaults. See
  [Audio](../services/audio.md).
- **Speakers**: no tuning is shipped. EasyEffects is installed if a
  preset for this model turns out to be worth using.
- **Heavier layers**: what yarrow leaves out, and what each would take
  to add, is listed on the [yarrow](yarrow.md#what-it-deliberately-leaves-out)
  page.
