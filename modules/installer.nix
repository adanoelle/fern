# modules/installer.nix — a bootable installer USB for any machine in the flake
#
# Two packages, x86_64 only:
#
#   installer-iso  the NixOS installer, built from this flake's nixpkgs
#                  pin so the stick and the installed system agree on
#                  kernel and firmware. It carries what an install of a
#                  fern host needs (git, flakes, ssh-to-age, NetworkManager)
#                  and `fern-install`, which walks through the steps.
#   write-usb      builds that image and writes it to a USB drive chosen
#                  from a list. `just usb` runs it.
#
# This is not an aspect: the installer is its own small system, with
# none of the fleet's overlays, so it comes from the binary cache
# instead of being built here. The walkthrough is
# book/src/operations/installer-usb.md.
{ inputs, ... }:
{
  perSystem =
    {
      pkgs,
      lib,
      system,
      ...
    }:
    lib.optionalAttrs (system == "x86_64-linux") {
      packages =
        let
          installer = inputs.nixpkgs.lib.nixosSystem {
            inherit system;
            modules = [
              (inputs.nixpkgs + "/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix")
              (
                { pkgs, lib, ... }:
                {
                  # New laptops need a new kernel to bring up Wi-Fi and
                  # graphics. ZFS does not build against the newest
                  # kernels and no host uses it.
                  boot.kernelPackages = pkgs.linuxPackages_latest;
                  boot.supportedFilesystems.zfs = lib.mkForce false;

                  nixpkgs.config.allowUnfree = true;
                  hardware.enableAllFirmware = true;

                  # Wi-Fi is `nmtui`: the stock installer already runs
                  # NetworkManager with wpa_supplicant behind it. Do not
                  # turn networking.wireless off here; that removes the
                  # wpa_supplicant unit and leaves Wi-Fi "unavailable".

                  nix.settings.experimental-features = [
                    "nix-command"
                    "flakes"
                  ];

                  environment.systemPackages = [
                    pkgs.git
                    pkgs.ssh-to-age
                    pkgs.parted
                    fernInstall
                  ];

                  # Quicker to build than the default xz, a little larger
                  isoImage.squashfsCompression = "zstd -Xcompression-level 6";

                  users.motd = ''

                    fern installer. Wi-Fi: nmtui. Then:

                      fern-install            the steps, in order
                  '';
                }
              )
            ];
          };

          # Runs on the installer, as the `nixos` user. Each step is one
          # section of the walkthrough.
          fernInstall = pkgs.writeShellApplication {
            name = "fern-install";
            runtimeInputs = [
              pkgs.git
              pkgs.ssh-to-age
              pkgs.parted
              pkgs.openssh
              pkgs.util-linux
              pkgs.e2fsprogs
              pkgs.dosfstools
            ];
            text = ''
              repo="''${FERN_REPO:-https://github.com/adanoelle/fern}"
              user="''${FERN_USER:-ada}"

              usage() {
                cat <<EOF
              fern-install: install a host from the fern flake.

                fern-install disk <device>         1. erase and format a disk, mount it at /mnt
                                                      (EFI 1 GiB + ext4, no swap, no encryption)
                fern-install key <host>            2. create the host's SSH key and print its
                                                      age key, to register in .sops.yaml
                fern-install install <host> [branch]
                                                   3. clone fern, generate hardware.nix,
                                                      install, set $user's password

              Step 1 is optional: partition by hand and mount at /mnt (and /mnt/boot)
              for any other layout. Between 2 and 3, register the age key on a machine
              that can edit secrets and push the branch.

              Wi-Fi: nmtui
              EOF
              }

              need_mnt() {
                mountpoint -q /mnt || {
                  echo "Nothing is mounted at /mnt. Run 'fern-install disk <device>' or mount by hand." >&2
                  exit 1
                }
              }

              cmd="''${1:-}"
              case "$cmd" in
                disk)
                  disk="''${2:?usage: fern-install disk <device>, for example /dev/nvme0n1}"
                  [ -b "$disk" ] || { echo "$disk is not a block device." >&2; exit 1; }
                  lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS "$disk"
                  echo
                  echo "Everything on $disk will be erased."
                  read -r -p "Type $disk to go on: " answer
                  [ "$answer" = "$disk" ] || { echo "Not erased."; exit 1; }

                  case "$disk" in
                    *[0-9]) part="''${disk}p" ;;
                    *) part="$disk" ;;
                  esac

                  sudo parted --script "$disk" -- \
                    mklabel gpt \
                    mkpart ESP fat32 1MiB 1GiB \
                    set 1 esp on \
                    mkpart primary ext4 1GiB 100%
                  sudo udevadm settle
                  sudo mkfs.fat -F 32 -n BOOT "''${part}1"
                  sudo mkfs.ext4 -F -L nixos "''${part}2"
                  sudo udevadm settle
                  sudo mount "''${part}2" /mnt
                  sudo mount --mkdir -o umask=077 "''${part}1" /mnt/boot
                  echo
                  echo "Mounted at /mnt. Next: fern-install key <host>"
                  ;;

                key)
                  host="''${2:?usage: fern-install key <host>}"
                  need_mnt
                  key=/mnt/etc/ssh/ssh_host_ed25519_key
                  if sudo test -e "$key"; then
                    echo "A host key already exists; keeping it."
                  else
                    sudo mkdir -p /mnt/etc/ssh
                    sudo ssh-keygen -q -t ed25519 -N "" -C "root@$host" -f "$key"
                  fi
                  echo
                  echo "The age key for $host (public, safe to copy anywhere):"
                  echo
                  sudo cat "$key.pub" | ssh-to-age
                  echo
                  echo "On a machine that can edit secrets, on a branch of fern:"
                  echo "  1. .sops.yaml: add '- &host_$host <that key>' under keys, and"
                  echo "     '*host_$host' to the age list of the secrets/main.yaml rule"
                  echo "  2. sops updatekeys secrets/main.yaml"
                  echo "  3. commit and push the branch"
                  echo
                  echo "Then here: fern-install install $host <branch>"
                  ;;

                install)
                  host="''${2:?usage: fern-install install <host> [branch]}"
                  branch="''${3:-main}"
                  need_mnt
                  sudo test -e /mnt/etc/ssh/ssh_host_ed25519_key || {
                    echo "No host key yet. Run 'fern-install key $host' first." >&2
                    exit 1
                  }

                  src="/mnt/home/$user/src/fern"
                  if [ ! -d "$src/.git" ]; then
                    sudo mkdir -p "$(dirname "$src")"
                    sudo chown "$(id -u)" "$(dirname "$src")"
                    git clone --branch "$branch" "$repo" "$src"
                  fi
                  cd "$src"
                  git switch "$branch"

                  [ -f "modules/host-$host.nix" ] || {
                    echo "modules/host-$host.nix is not on branch $branch: the host is not in the flake yet." >&2
                    exit 1
                  }

                  sudo nixos-generate-config --root /mnt
                  mkdir -p "hosts/$host"
                  cp /mnt/etc/nixos/hardware-configuration.nix "hosts/$host/hardware.nix"
                  git add "hosts/$host/hardware.nix"

                  sudo nixos-install --flake ".#$host"
                  echo
                  echo "A password for $user:"
                  sudo nixos-enter --root /mnt -c "passwd $user"
                  sudo nixos-enter --root /mnt -c "chown -R $user:users /home/$user"
                  echo
                  echo "Done. Reboot, log in as $user, then in ~/src/fern commit"
                  echo "hosts/$host/hardware.nix and push."
                  ;;

                *)
                  usage
                  ;;
              esac
            '';
          };

          iso = installer.config.system.build.isoImage;
        in
        {
          installer-iso = iso;

          write-usb = pkgs.writeShellApplication {
            name = "write-usb";
            runtimeInputs = [
              pkgs.util-linux
              pkgs.coreutils
            ];
            text = ''
              image=$(echo ${iso}/iso/*.iso)
              size=$(stat -L -c %s "$image")

              # USB drives only: never offers an internal disk.
              mapfile -t drives < <(lsblk -dnpo NAME,TRAN,TYPE | awk '$2 == "usb" && $3 == "disk" { print $1 }')
              if [ "''${#drives[@]}" -eq 0 ]; then
                echo "No USB drive found. Plug one in and run this again." >&2
                exit 1
              fi

              echo "Image: $image ($((size / 1024 / 1024)) MiB)"
              echo
              echo "USB drives:"
              lsblk -dpo NAME,SIZE,VENDOR,MODEL "''${drives[@]}"
              echo
              read -r -p "Drive to erase and write (for example ''${drives[0]}): " target

              ok=no
              for d in "''${drives[@]}"; do
                [ "$d" = "$target" ] && ok=yes
              done
              [ "$ok" = yes ] || { echo "$target is not one of the USB drives listed. Nothing written."; exit 1; }

              if [ "$(lsblk -bdno SIZE "$target")" -lt "$size" ]; then
                echo "$target is smaller than the image. Nothing written." >&2
                exit 1
              fi

              echo
              echo "Everything on $target will be erased:"
              lsblk -po NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS "$target"
              read -r -p "Type yes to write: " answer
              [ "$answer" = yes ] || { echo "Nothing written."; exit 1; }

              # Mounted partitions would be written under a live filesystem.
              while read -r part; do
                sudo umount "$part" 2>/dev/null || true
              done < <(lsblk -lnpo NAME "$target" | tail -n +2)

              sudo dd if="$image" of="$target" bs=4M conv=fsync oflag=direct status=progress
              sync
              echo
              echo "Written. Boot the machine from it (Secure Boot off), then run fern-install."
            '';
          };
        };
    };
}
