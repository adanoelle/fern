# Installer USB

> One command makes a bootable installer for any machine in the flake,
> and the stick carries a helper that does the install steps. The code
> is `modules/installer.nix`.

**Goes on:** nothing. The installer is its own small system, built from
this flake's nixpkgs pin, not an aspect a host includes.

## Make the stick

Plug in a USB drive (2 GiB or more) and, from the repository:

```bash
just usb
```

It builds the image, lists the USB drives it found, asks which one to
erase, and writes it. Internal disks are never offered. It works on
NixOS and on the [work laptop](../machines/work-laptop.md) alike; `sudo`
is asked for at the write.

`just iso` builds the image without writing it and leaves it at
`result-iso/iso/`.

The image takes its kernel and firmware from the same pin the installed
system will use, with the newest kernel that pin has. If the stick
brings up Wi-Fi and graphics, the installed system will too. If it does
not, the pin is too old for the hardware: `just update`, then make the
stick again.

## Install from it

Boot the machine from the stick with Secure Boot off. Connect with
`nmtui` if there is no cable. Then:

| Step | Command | What it does |
| --- | --- | --- |
| 1 | `fern-install disk /dev/nvme0n1` | Erases the disk after you type its name; 1 GiB EFI partition and ext4, mounted at `/mnt`. No swap, no encryption. |
| 2 | `fern-install key <host>` | Creates the host's SSH key and prints its age key. |
| | *on a machine that can edit secrets* | Register that key in `.sops.yaml` on a branch, `sops updatekeys secrets/main.yaml`, push. See [sops-nix](../security/sops-nix.md). |
| 3 | `fern-install install <host> <branch>` | Clones fern, writes the generated `hosts/<host>/hardware.nix`, installs, and asks for the user's password. |

Step 1 is optional. For another layout, partition by hand and mount the
result at `/mnt` and `/mnt/boot`; steps 2 and 3 only need the mounts.

The host has to be in the flake before step 3:
[Adding a Host](adding-a-host.md) covers the topology line and the host
aspect. `fern-install` with no arguments prints the steps.

After the reboot, commit `hosts/<host>/hardware.nix` from `~/src/fern`
on the new machine and push.
[Installing yarrow](../machines/installing-yarrow.md) is the same
sequence written out by hand, with the checks to make afterwards.
