# Install NixOS

This recipe erases **one dedicated disk**. It does not preserve Fedora or any
other data on that disk. Back up anything you need first. If NixOS will share
a disk with Fedora, stop here: do not use the partitioning commands below.

## 1. Boot the installer

Download and verify the official **NixOS minimal x86_64 ISO**. Boot it in UEFI
mode with Secure Boot disabled (this config does not set up signing), connect
to the internet, and plug in the USB drive containing a copy of this
repository. Make sure that copy includes the untracked Nix files.

Become root and identify the target disk by model and size:

```sh
sudo -i
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL,SERIAL
ls -l /dev/disk/by-id/
```

## 2. Partition and encrypt the dedicated disk

Set `DISK` to the whole-disk ID (not an ID ending in `-part1`). Check its model
and size again before continuing. These commands erase the selected disk.

```sh
DISK=/dev/disk/by-id/REPLACE_WITH_WHOLE_DISK_ID
ESP="${DISK}-part1"
CRYPT="${DISK}-part2"
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL,SERIAL "$DISK"
read -r -p "Type WIPE to erase this entire disk: " answer
[ "$answer" = WIPE ] || exit 1

parted --script "$DISK" mklabel gpt
parted --script "$DISK" mkpart ESP fat32 1MiB 1025MiB
parted --script "$DISK" set 1 esp on
parted --script "$DISK" mkpart cryptroot 1025MiB 100%
partprobe "$DISK"
udevadm settle

mkfs.fat -F 32 -n NIXBOOT "$ESP"
cryptsetup luksFormat --type luks2 "$CRYPT"
cryptsetup open "$CRYPT" cryptroot
mkfs.btrfs -L nixroot /dev/mapper/cryptroot

mount -o subvolid=5 /dev/mapper/cryptroot /mnt
btrfs subvolume create /mnt/@
btrfs subvolume create /mnt/@home
btrfs subvolume create /mnt/@nix
umount /mnt

mount -o subvol=@,compress=zstd,noatime /dev/mapper/cryptroot /mnt
mkdir -p /mnt/{boot,home,nix}
mount -o subvol=@home,compress=zstd,noatime /dev/mapper/cryptroot /mnt/home
mount -o subvol=@nix,compress=zstd,noatime /dev/mapper/cryptroot /mnt/nix
mount "$ESP" /mnt/boot
findmnt -R /mnt
```

This layout has no swap partition or hibernation. Keep the LUKS passphrase
safe; add swap later if wanted.

## 3. Generate hardware config and build

Set `REPO` to the repository copy on the USB drive. Replace the placeholder
hardware config in that copy with the generated file:

```sh
REPO=/absolute/path/to/Dotfiles
nixos-generate-config --root /mnt
cp /mnt/etc/nixos/hardware-configuration.nix \
  "$REPO/nix/hosts/laptop/hardware-configuration.nix"
```

Review the generated file. Confirm it describes `/`, `/boot`, and the LUKS
device. Then build the configured system:

```sh
nix --extra-experimental-features 'nix-command flakes' build --no-link \
  "path:$REPO#nixosConfigurations.laptop.config.system.build.toplevel"
```

Do not install if the build fails or the generated mount/encryption settings
are wrong.

## 4. Install and set the account password

These commands install to the filesystems mounted at `/mnt`:

```sh
nixos-install --root /mnt --flake "path:$REPO#laptop"
nixos-enter --root /mnt -c 'passwd user'
```

Reboot, remove the USB, select the NixOS boot entry, and unlock the encrypted
disk. If Fedora was meant to remain available, verify that it still boots.
Test displays, NVIDIA offload, suspend, networking, audio, Bluetooth, and
clipboard history. Keep backups and recovery media until boot and recovery
have been tested. See the [README](README.md) for post-install application
setup.
