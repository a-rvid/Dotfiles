# NixOS and Niri

This flake prepares a Niri/Noctalia desktop for the `laptop` host. It does not
install NixOS or change the current Fedora installation.

## Before installing

See the [installation plan](INSTALL.md). **Do not install with the checked-in
[`hardware-configuration.nix`](nix/hosts/laptop/hardware-configuration.nix):**
its filesystem and LUKS devices are placeholders.

The machine-specific username, home directory, hostname, and hardware live in
[`nix/hosts/laptop`](nix/hosts/laptop) and [`nix/home.nix`](nix/home.nix).

To add a host, add a host module and generated hardware file under `nix/hosts`,
then add a separate `nixosConfigurations` entry in [`flake.nix`](flake.nix).
Adjust its user and home settings rather than reusing the laptop's identifiers.
The flake lock pins Nix inputs, but Flatpak application commits are not pinned.
Flatpaks are installed by the NixOS Flatpak service and need network access.

For a local build without changing the running system:

```sh
nix build 'path:/absolute/path/to/Dotfiles#nixosConfigurations.laptop.config.system.build.toplevel'
```

`path:` includes untracked files. A Git flake reference such as `.#laptop`
only includes files Git knows about, so add the new configuration files to Git
before using that form.

## Desktop

| Shortcut | Action |
| --- | --- |
| Super+Return | Open foot |
| Super+D | Noctalia launcher |
| Super+V | Clipboard history |
| Super+C | Pick a screen color and copy its hex value |
| Super+S | Search and switch to a window (`/win`) |
| Super+. | Emoji picker (`/emo`; selection copies the emoji) |
| Super+F | Fullscreen |
| Super+O | Niri overview |
| Super+1–0 | Switch named workspace; add Shift to move a window |
| Super+Shift+S or Print | Copy a region screenshot |
| Super+Shift+Q | Close window |
| Super+Shift+E | Exit Niri |

Niri uses a scrolling layout rather than Sway's layout. Noctalia's taskbar
replaces the Sway-specific tabs widget. Foot keeps 0.9 background opacity;
Noctalia uses glass panels and a translucent bar; Niri applies non-xray blur.
Exact visual matching and Swedish-keyboard shortcuts must be checked on the
target display. Noctalia's GUI-managed state may override declarative settings.
Clipboard history is built into Noctalia; GNOME Keyring provides encrypted
persistence when its login keyring is unlocked. Copies not marked sensitive
by their source may appear in history.

The laptop uses AMD graphics for the desktop and NVIDIA PRIME offload for
applications launched with `nvidia-offload <command>`. Its NVIDIA driver uses
proprietary userspace and firmware with NVIDIA's recommended open kernel
modules for Ampere GPUs, rather than nouveau. On the target, test offloading,
external displays, power use, and suspend; keep a bootable rollback or recovery
option in case graphics fail. A Minesweeper application is intentionally not
selected yet.

## Search and local tools

### Spotify

Create a Spotify developer application with Web API access and register
`http://127.0.0.1:8989/login` as its redirect URI. In
`~/.config/spotify-player/app.toml`, set `client_id` to its client ID and
`login_redirect_uri` to that URI, then run `spotify_player authenticate` and
approve the browser login. Search using `/sp` in the launcher. Playback needs
an available Spotify device and usually Premium; development-mode accounts
may also need to be allowlisted. The Flatpak Spotify client supplies the
desktop ID expected by the provider. The pinned `spotify_player` version is
the one compatible with this provider's token cache. See the
[provider setup guide](https://github.com/XLofi/noctalia-spotify-search#personal-application-setup).
Do not commit the token cache.

### Bitwarden

For a self-hosted server, first run `bw config server https://your-server` in
a terminal. In the launcher, type `/bw`, choose Log in, and complete login in
the terminal; unlock through the plugin's password panel. Search item names
with `/bw`, then select a result to copy its password. Missing passwords
produce an error. Autotype is disabled. Login credentials are not placed in
command arguments; terminal login can display a session key, so do not save,
share, or commit it.

**Security:** while unlocked, the plugin's `bw serve` listens on
`127.0.0.1:8087`, and any local process that can reach it can read vault
data. Lock the vault when not in use. The configured timeout is 15 minutes
of inactivity; copied secrets are excluded from Noctalia's history and
cleared after 30 seconds if the clipboard has not changed. Other applications
or clipboard managers can still read or retain clipboard data.
Do not pass passwords, API keys, or session tokens in commands or commit them.

### CyberChef and IT Tools

The Nix `cyberchef` package provides a launcher and the `cyberchef` command;
the command opens its packaged HTML with `xdg-open`. The old vendored copy is
left in this repository only to avoid breaking the current Fedora desktop;
it is not installed by Home Manager. Do not restore its old user desktop
entry onto NixOS, where it would shadow the packaged launcher.

IT Tools is served by nginx at <http://127.0.0.1:8787/> and has a desktop
entry. It is bound to localhost, not the network.

## Validation

After installation, test login and lock/suspend, audio and microphone,
networking/Bluetooth, display detection and refresh rate, graphics and blur,
screenshots, and each Flatpak. Test Spotify authentication and playback,
Bitwarden login/search/lock and clipboard expiry, the color picker, and the
local IT Tools and CyberChef launchers. The existing Emacs configuration
installs its own Emacs packages on first use and therefore needs network access.
