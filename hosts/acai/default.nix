# Machine-specific configuration for "acai"
# Hardware, boot, hostname, and user account live here.
# Shared behaviour is in modules/nixos/.
{
  config,
  pkgs,
  lib,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
  ];

  # ── Boot ──────────────────────────────────────────────────
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;
  # kvm-amd kernel module is declared in hardware-configuration.nix
  boot.binfmt.emulatedSystems = ["aarch64-linux"];

  # ── Hardware ──────────────────────────────────────────────
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-compute-runtime
    ];
  };

  # ── Identity ──────────────────────────────────────────────
  networking.hostName = "acai";

  # ── Users ─────────────────────────────────────────────────
  users.users.marauder = {
    isNormalUser = true;
    description = "marauder";
    extraGroups =
      ["networkmanager" "wheel"]
      ++ lib.optionals config.virtualisation.libvirtd.enable ["kvm" "libvirtd"];
    shell = pkgs.zsh;
  };

  # ── Acai Specific Services ───────────────────────────────
  services.xserver = {
    xkb.layout = "us";
    xkb.variant = "dvorak";
  };
  console.useXkbConfig = true;

  system.stateVersion = "26.05";
}
