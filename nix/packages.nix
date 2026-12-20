{ lib, pkgs, inputs, ... }:
let
  spotifyPkgs = import inputs.spotify-nixpkgs {
    system = pkgs.stdenv.hostPlatform.system;
  };
in
{
  home.packages = with pkgs; [
    inputs.zen-browser.packages.${stdenv.hostPlatform.system}.default
    audacity
    bitwarden-cli
    btop
    emacs-pgtk
    foot
    gimp
    hyprpicker
    imagemagick
    libheif
    (python3.withPackages (ps: with ps; [ numpy scipy pip ]))
    qbittorrent
    spotifyPkgs.spotify-player
    thunderbird
    vscode
    wineWow64Packages.stable
    xdg-utils
    xwayland-satellite
    yt-dlp

    # Development and command-line tools explicitly requested on Fedora.
    binutils
    (lib.setPrio 11 clang)
    cloc
    cmake
    cyberchef
    gcc
    gdb
    gnumake
    meson
    ninja
    nodejs
    pkg-config
    (rust-bin.stable.latest.default.override {
      extensions = [ "rust-analyzer" ];
      targets = [ "x86_64-pc-windows-gnu" ];
    })
    rust-bindgen
    pkgsCross.mingw-msvcrt-x86_64.stdenv.cc
    pkgsCross.mingw-msvcrt-x86_64.stdenv.cc.bintools
    ruby
    yarn
    cairo
    ffmpeg
    gtk3
    json_c
    libevdev
    libnotify
    libsodium
    pango
    pulseaudio

    binwalk
    curl
    dnsutils
    exiftool
    fd
    file
    foremost
    fzf
    git
    gobuster
    hexedit
    jq
    ltrace
    mupdf
    nettools
    nmap
    openssl
    p7zip
    patch
    perl
    poppler-utils
    procps
    pwgen
    qpdf
    ripgrep
    rlwrap
    socat
    squashfsTools
    steghide
    stow
    strace
    tcpdump
    tmux
    unzip
    vim
    neovim
    wget
    whois
    wireshark
    wl-clipboard

    # These are specialized security tools, not needed by the desktop itself.
    hashcat
    hydra
    john
  ];
}
