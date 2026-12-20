{ pkgs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ../../system.nix
  ];

  networking.hostName = "laptop";

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  boot.kernelModules = [ "amdgpu" "nvidia" "nvidia_modeset" "nvidia_drm" ];
  services.xserver.videoDrivers = [ "amdgpu" "nvidia" ];

  hardware.nvidia = {
    # NVIDIA recommends its open kernel modules for this Ampere GPU; the
    # NVIDIA userspace driver and GPU firmware remain proprietary.
    open = true;
    modesetting.enable = true;
    prime = {
      amdgpuBusId = "PCI:4:0:0";
      nvidiaBusId = "PCI:1:0:0";
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
    };
  };

  users.users.user = {
    isNormalUser = true;
    extraGroups = [ "networkmanager" "wheel" "video" "audio" ];
    shell = pkgs.bash;
  };

  system.stateVersion = "26.05";
}
