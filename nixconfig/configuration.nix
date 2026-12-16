# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, pkgs, lib, ... }:
let
  nvidiaPkg = config.hardware.nvidia.package;
in
{
  imports =
    [ # Include the results of the hardware scan.
    ./hardware-configuration.nix
  ];
  
  # Keep the NVIDIA driver state loaded on your headless server
  hardware.nvidia.nvidiaPersistenced = true;

    services.lact = {
    enable = true;
    settings = {
      version = 5;
      daemon = {
        log_level = "info";
        admin_group = "wheel";
        disable_clocks_cleanup = false;
      };
      apply_settings_timer = 5;
      gpus."10DE:2BB4-10DE:204C-0000:c1:00.0" = 
      {
        #mem_clock_offsets."0" = 0;
        power_cap = 300.0; # Must be a float within 250.0 - 325.0
      };
      profiles.Overclocked.gpus."10DE:2BB4-10DE:204C-0000:c1:00.0" =
      {
        power_mizer_mode = "PreferMaximumPerformance";
        power_cap = 325;
        mem_clock_offsets."0" = 2700;
        gpu_clock_offsets."0" = 300;
        max_core_clock = 2300;
        min_core_clock = 210;
      };
      current_profile = "Overclocked";
    };
  };

  # Strip quotes from numeric p-state keys ('0': -> 0:) when NixOS copies settings to /etc/lact/config.yaml
  systemd.services.lactd.preStart = lib.mkAfter ''
    ${pkgs.gnused}/bin/sed -i -E "s/^([[:space:]]*)'([0-9]+)':/\1\2:/g" /etc/lact/config.yaml
  '';


  services.open-webui = {
    enable = true;
    port = 8080;
    host = "0.0.0.0";
    environment = {
      ENABLE_OLLAMA_API = "False";
      ENABLE_OPENAI_API = "True";
      OPENAI_API_BASE_URL = "http://127.0.0.1:8000/v1";
      ENABLE_WEB_SEARCH = "True";
      WEB_SEARCH_ENGINE = "duckduckgo";
    };
  };

  # log to ram to minimize ssd writing
  services.journald.settings.Journal = {
    Storage = "volatile";
    RuntimeMaxUse = "100M";
  };

   # use none schedule for nvme drive to improve speed
  services.udev.extraRules = ''
    ACTION=="add|change", KERNEL=="nvme[0-9]*n[0-9]*p[0-9]*", ATTR{queue/scheduler}="none"
    KERNEL=="uinput", MODE="0660", GROUP="input", SYMLINK+="uinput"
  '';

  # Systemd service for remote-managed Cloudflare Tunnel
  systemd.services.cloudflare-llm-tunnel = {
    enable = false;
    description = "Cloudflare Tunnel for Local LLM";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      ExecStart = "${pkgs.cloudflared}/bin/cloudflared tunnel --no-autoupdate run --token-file /tmp/cloudflaredtoken";
      Restart = "always";
      RestartSec = "5s";
      User = "nobody";
      Group = "nogroup";

      # Basic systemd sandboxing
      ProtectSystem = "full";
      ProtectHome = true;
      NoNewPrivileges = true;
    };
  };

  # Systemd service for remote-managed Cloudflare Tunnel
  systemd.services.basalt = {
    enable = false;
    description = "Basalt";
    # Start after network is up (use "multi-user.target" if it doesn't need network)
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    environment = {
      NIX_PATH = "nixpkgs=${pkgs.path}";
    };
    serviceConfig = {
      # Replace with the actual path to your binary
      ExecStart = ''
        ${pkgs.nix}/bin/nix-shell /home/chafey/aibox/shell.nix --run "/home/chafey/aibox/basalt/bin/basalt serve --config ${../config/q38fn.json}"
      '';
      #ExecStart = "/home/chafey/src/basalt/basalt/bin/basalt serve --config q38fn.json";

      # Run as a specific user rather than root (recommended)
      User = "chafey";
      Group = "users";

      # Automatically restart if the program crashes
      Restart = "always";
      RestartSec = "5s";

      # Set working directory if your app relies on relative paths
      WorkingDirectory = "/home/chafey/aibox/basalt";
    };
  };

  # enable huge pages and prevent swap thrashing
  boot.kernelParams = [
    "transparent_hugepage=always" # enable huge pages for better AVX512 support with basalt
    "vmswappiness=1" # discourage swapping applications to swap
    "pcie_aspm=off"  # turn off power management on GPU
  ];

  # disable firewall
  networking.firewall.enable = false;

  # enable ld system wide
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc.lib
    zlib
  ];

  # nvidia
  hardware.graphics.enable = true;
  services.xserver.videoDrivers = ["nvidia"];
  hardware.nvidia.open = true;

  # Enable the OpenSSH Daemon
  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;
  };

  # Enable Docker
  virtualisation.docker.enable = true;

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # set hostname
  networking.hostName = "nixostr";

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "America/Chicago";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users."chafey" = {
    isNormalUser = true;
    description = "Chris Hafey";
    extraGroups = [ "networkmanager" "wheel" "docker"];
    packages = with pkgs; [
    #  thunderbird
  ];
};

  # Direnv
  programs.direnv.enable = true;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).

  environment.systemPackages = with pkgs; [
    ((vim-full.override { }).customize {
      name = "vim";
      vimrcConfig.customRC = ''
        syntax on
        filetype plugin indent on

        set expandtab
        set tabstop=2
        set shiftwidth=2
        set softtabstop=2
        set smarttab
        set autoindent
      '';
    })
    cloudflared
    open-webui
    git
    wget
    curl
  ];

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.11"; # Did you read the comment?

}
