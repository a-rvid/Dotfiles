{ config, lib, pkgs, inputs, ... }:
let
  bitwardenPlugin = pkgs.applyPatches {
    name = "noctalia-bitwarden-safe";
    src = inputs.noctalia-plugins + "/bitwarden";
    patches = [ ./bitwarden-safety.patch ];
    postPatch = ''
      cp ${./bitwarden-login.luau} login.luau
    '';
  };
  plugins = pkgs.linkFarm "noctalia-plugins" [
    { name = "spotify"; path = inputs.spotify-search; }
    { name = "bitwarden"; path = bitwardenPlugin; }
  ];
  configDir = ../.config;
in
{
  imports = [ ./packages.nix ];

  home.username = "user";
  home.homeDirectory = "/home/user";
  home.stateVersion = "26.05";
  home.sessionVariables.TERMINAL = "foot";

  xdg.configFile = {
    "niri/config.kdl".source = ./niri.kdl;
    "foot/foot.ini".source = configDir + "/foot/foot.ini";
    "emacs/init.el".source = configDir + "/emacs/init.el";
    "emacs/config.el".source = configDir + "/emacs/config.el";
    "emacs/packages.el".source = configDir + "/emacs/packages.el";
    "emacs/keybinds.el".source = configDir + "/emacs/keybinds.el";
    "emacs/telescope.el".source = configDir + "/emacs/telescope.el";
    "noctalia/sync-foot-theme.sh".source = configDir + "/noctalia/sync-foot-theme.sh";
    "noctalia/config.toml".text = ''
      [shell]
      polkit_agent = true
      font_family = "Iosevka Propo"
      clipboard_enabled = true

      [shell.shadow]
      alpha = 0

      [shell.panel]
      transparency_mode = "glass"
      shadow = false

      [bar.default]
      thickness = 26
      start = ["launcher", "wallpaper", "workspaces", "taskbar", "cat"]
      panel_overlap = 18
      margin_edge = 18
      margin_ends = 26
      margin_opposite_edge = 10
      radius = 18
      widget_spacing = 8
      background_opacity = 0.3
      capsule_opacity = 0.42
      shadow = false
      contact_shadow = false

      [widget.workspaces]
      focused_color = "primary"
      occupied_color = "secondary"

      [widget.taskbar]
      only_active_workspace = true

      [dock]
      shadow = false

      [shell.launcher]
      layout = "simple"
      categories = false
      compact = true

      [shell.launcher.providers."notfinaldev/spotify:tracks"]
      prefix = "sp"
      global = true

      [plugins]
      enabled = ["notfinaldev/spotify", "noctalia/bitwarden"]
      auto_update = "none"

      [[plugins.source]]
      name = "nix-managed"
      kind = "path"
      location = "${plugins}"
      enabled = true

      [plugin_settings."noctalia/bitwarden"]
      copy_field = "password"
      clear_clipboard_seconds = 30
      vault_timeout = "custom"
      vault_timeout_custom_minutes = 15
    '';
  };

  home.file = {
    ".local/share/applications/emacs.desktop".source = ../.local/share/applications/emacs.desktop;
    ".local/share/icons/hicolor/scalable/apps/it-tools.svg".source = ../.local/share/icons/hicolor/scalable/apps/it-tools.svg;
  };

  xdg.desktopEntries.it-tools = {
    name = "IT Tools";
    comment = "Handy tools for developers, served locally";
    exec = "xdg-open http://127.0.0.1:8787";
    icon = "it-tools";
    terminal = false;
    categories = [ "Utility" "Development" ];
  };

  programs.home-manager.enable = true;
}
