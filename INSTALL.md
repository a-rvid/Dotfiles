# NixOS installation plan

This is a plan for a **fresh, encrypted installation**, not a partitioning
recipe. Nothing has been installed or erased yet. The disk layout remains
undecided; do not run installation commands until it is chosen and verified.

## Decisions and preparation

1. Decide whether NixOS gets a separate disk or shares one with Fedora.
   Identify which existing partitions and data must remain untouched. Decide
   the EFI System Partition (ESP), encrypted LUKS container, filesystem,
   Btrfs subvolumes if used, and swap/hibernation arrangement.
2. The current systemd-boot configuration expects an accessible boot
   partition; mounting an ESP at `/boot` is one option. If choosing another
   layout, adjust the bootloader configuration to match. The ESP and boot
   files are normally unencrypted. A shared ESP or EFI boot entries may
   affect Fedora's boot setup, so plan and back them up before changing them.
   Secure Boot signing is not configured in this flake; plan the firmware
   settings or signing setup before installation.
3. Back up personal files, SSH keys, account recovery information, and any
   application data to separate media. Verify that the backup can be restored.
   Keep recovery media and your LUKS recovery method available.
4. Prepare official NixOS installation media, verify its download, boot it
   in UEFI mode, and connect to the internet. Check that the installer can see
   the intended disk and the hardware. This flake targets `x86_64-linux`.
5. Decide the username and home directory. The checked-in configuration uses
   `user` and `/home/user`; change both the host and Home Manager settings if
   another account name is wanted.

## Install after the layout is decided

1. Prepare the chosen storage and LUKS encryption **only after independently
   confirming the device identifiers and backups**. This plan intentionally
   provides no partitioning, formatting, or LUKS creation commands.
2. Unlock and mount the intended root at `/mnt` and mount the other chosen
   filesystems, including the boot partition, at their target locations under
   `/mnt`. Verify the mounts and free space before continuing.
3. Make this repository available at a writable absolute path in the live
   environment. The flake and Nix files are currently untracked until added
   to Git, so ensure the copy includes them. Set `REPO` to that path:

   ```sh
   REPO=/absolute/path/to/Dotfiles
   ```

4. Generate the target hardware configuration and replace the checked-in
   placeholder:

   ```sh
   sudo nixos-generate-config --root /mnt
   cp /mnt/etc/nixos/hardware-configuration.nix "$REPO/nix/hosts/laptop/hardware-configuration.nix"
   ```

   Review the generated file carefully. Add or correct
   `boot.initrd.luks.devices`, filesystem devices, subvolume mount options,
   and swap as required by the chosen layout. The generated file may not
   contain all encryption settings. The passphrase must be usable with the
   keyboard layout available at early boot.
5. Build before installing. This evaluates the actual repository, including
   untracked files, but does not activate the system:

   ```sh
   nix --extra-experimental-features 'nix-command flakes' build --no-link \
     "path:$REPO#nixosConfigurations.laptop.config.system.build.toplevel"
   ```

   Resolve any build errors and recheck the mount points and hardware file.
   The build alone does not prove that the disk layout can boot.
6. Only when ready to install to the mounted target:

   ```sh
   sudo nixos-install --root /mnt --flake "path:$REPO#laptop"
   sudo nixos-enter --root /mnt -c 'passwd user'
   ```

   If the account name was changed, use that name instead. The installer may
   update EFI boot entries. Do not copy passwords or keys into the repository
   or the Nix store.

## First boot and recovery

- Boot the new NixOS entry, unlock the encrypted volume, and sign in. Confirm
  that Fedora still boots if it was meant to be retained.
- Test Niri, the internal and external displays, NVIDIA offload, suspend,
  networking, Bluetooth, audio, screenshots, and clipboard history. Test the
  requested applications, Spotify and Bitwarden setup, and local IT Tools as
  described in the [README](README.md).
- Restore personal data selectively. Back up conflicting dotfiles rather than
  overwriting Home Manager's managed files. Keep the installation media and
  backups until boot, unlock, and recovery have been tested.
- Flatpak installations require network access, and their application commits
  are not pinned by the flake lock. Verify that the requested apps finish
  installing.
