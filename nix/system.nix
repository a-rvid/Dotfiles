{ inputs, pkgs, ... }:
{
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [ inputs.rust-overlay.overlays.default ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  networking.networkmanager.enable = true;
  time.timeZone = "Europe/Stockholm";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "sv-latin1";

  hardware.bluetooth.enable = true;
  services.blueman.enable = false;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;
  security.polkit.enable = true;

  programs.niri.enable = true;
  programs.niri.useNautilus = false;
  programs.noctalia = {
    enable = true;
    package = pkgs.noctalia.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        (builtins.path { path = ./noctalia-clipboard.patch; name = "noctalia-clipboard.patch"; })
      ];
    });
  };
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;
  services.greetd = {
    enable = true;
    settings.default_session = {
      user = "greeter";
      command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd ${pkgs.niri}/bin/niri-session";
    };
  };

  services.flatpak = {
    enable = true;
    packages = [
      "org.signal.Signal"
      "org.vinegarhq.Sober"
      "com.bambulab.BambuStudio"
      "org.prismlauncher.PrismLauncher"
      "app.fluxer.Fluxer"
      "org.torproject.torbrowser-launcher"
      "com.spotify.Client"
    ];
  };

  services.nginx = {
    enable = true;
    virtualHosts."it-tools" = {
      listen = [{ addr = "127.0.0.1"; port = 8787; }];
      root = "${pkgs.it-tools}/lib";
      locations."/".tryFiles = "$uri $uri/ /index.html";
    };
  };

  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
  };

  fonts.packages = with pkgs; [
    nerd-fonts.iosevka
    iosevka
    noto-fonts-color-emoji
  ];
}
