{ config, pkgs, ... }:
{
  imports = [ /etc/nixos/hardware-configuration.nix ];

  # Boot: systemd-boot on EFI; canTouchEfiVariables lets the loader update the EFI boot entry.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 3;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "NIXMAULT";
  networking.networkmanager.enable = true;

  # Italian locale for time formatting and number separators.
  time.timeZone = "Europe/Rome";
  i18n.defaultLocale = "it_IT.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ALL = "it_IT.UTF-8";
    LC_TIME = "it_IT.UTF-8";
    LC_NUMERIC = "it_IT.UTF-8";
  };

  # Display manager: dms-greeter (DankMaterialShell) remembers the last session per user by default.
  programs.dms-greeter = {
    enable = true;
    compositor.name = "hyprland";
    configHome = "/home/mauro";
  };
  # Registers gnome-keyring's D-Bus service (org.freedesktop.secrets) so apps like VSCode/Brave
  # can find a Secret Service to store credentials in non-GNOME sessions.
  services.gnome.gnome-keyring.enable = true;
  # Unlock the GNOME keyring on login via greetd PAM.
  security.pam.services.greetd.enableGnomeKeyring = true;

  # gnome-shell's lock screen hardcodes the PAM service name "gdm-password" to authenticate
  # unlocking, regardless of which display manager started the session. Since we use
  # dms-greeter (not GDM), that PAM file doesn't exist and unlocking fails. This mirrors
  # exactly what NixOS's gdm module generates for that service, so the GNOME session's
  # screen lock works the same way it would under real GDM.
  security.pam.services.gdm-password = {
    text = ''
      auth substack login
      account include login
      password substack login
      session include login
    '';
  };

  # Hyprland — available as an alternative session alongside dms-greeter.
  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
    withUWSM = true;
  };

  # Enables Sway system-wide with the GTK wrapper (needed for GTK file dialogs, app theming).
  # Uses SwayFX (a Sway fork with compositor eye-candy: blur, rounded corners, drop shadows,
  # dim-inactive) instead of vanilla Sway — see home/programs/sway-laptop.nix for the effects config.
  # Extra packages are Wayland utilities that don't fit in home.packages (they need system-level access).
  programs.sway = {
    enable = true;
    package = pkgs.swayfx;
    wrapperFeatures.gtk = true;
    extraPackages = with pkgs; [
      swaylock
      swayidle
      wdisplays   # GUI monitor layout tool (identify output names for sway output config)
      grim        # Wayland screenshot
      slurp       # Region selector (used by grimshot)
      sway-contrib.grimshot
      wl-clipboard
      cliphist    # Clipboard history daemon
    ];
  };

  # DankMaterialShell — Sway shell/widget layer providing bar, spotlight, clipboard, and audio IPC.
  programs.dms-shell = {
    enable = true;
    systemd = {
      enable = true;
      # Restart the dms systemd service automatically when the NixOS config changes.
      restartIfChanged = true;
    };
  };

  # XDG portals: hyprland per Hyprland, gtk per file picker, wlr per Sway (screen sharing).
  xdg.portal = {
    enable = true;
    wlr.enable = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-hyprland
    ];
    config = {
      common.default = [ "gtk" ];
      hyprland = {
        default = [ "hyprland" "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "hyprland" ];
        "org.freedesktop.impl.portal.Screenshot" = [ "hyprland" ];
      };
    };
  };

  # GNOME — available as an additional session for other users alongside Sway/Hyprland.
  services.desktopManager.gnome.enable = true;

  # rtkit grants real-time scheduling priority to PipeWire, preventing audio glitches.
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    # 32-bit ALSA support is needed for Wine and older games.
    alsa.support32Bit = true;
    # PulseAudio compatibility layer so apps that use libpulse still work.
    pulse.enable = true;
    # module-x11-bell crashes the whole pipewire daemon (SEGV) whenever the X11
    # connection hits an I/O error, killing all audio including microphone input.
    extraConfig.pipewire."10-disable-x11-bell" = {
      "context.properties" = {
        "module.x11.bell" = false;
      };
    };
  };

  # Remove these two lines if the desktop board has no Bluetooth chip.
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;
  services.upower.enable = true;

  # AnyDesk: remote desktop daemon (unattended access).
  # No NixOS module exists for anydesk; run the daemon via a plain systemd service.
  # Avvio solo manuale (nessun wantedBy): `sudo systemctl start anydesk` / `stop anydesk`.
  systemd.services.anydesk = {
    description = "AnyDesk remote desktop daemon";
    after = [ "network.target" ];
    wantedBy = [ ];
    serviceConfig = {
      ExecStart = "${pkgs.anydesk}/bin/anydesk --service";
      Restart = "on-failure";
    };
  };

  # Primary user account.
  users.users.mauro = {
    isNormalUser = true;
    description = "Mauro";
    extraGroups = [
      "wheel"        # sudo
      "networkmanager"
      "audio"
      "video"
      "lp"           # printing
      "lpadmin"      # manage printers via CUPS web UI
      "plugdev"      # unprivileged USB device access via udisks2
    ];
    shell = pkgs.zsh;
  };

  # users.users.andrea = {
  #   isNormalUser = true;
  #   description = "Andrea";
  #   extraGroups = [ "networkmanager" "audio" "video" ];
  # };

  # users.users.laura = {
  #   isNormalUser = true;
  #   description = "Laura";
  #   extraGroups = [ "networkmanager" "audio" "video" ];
  # };

  # Must be true so the zsh module generates /etc/zshrc and zsh is available system-wide.
  programs.zsh.enable = true;

  # 1Password: CLI + GUI with polkit integration so the GUI can authenticate privileged operations.
  programs._1password.enable = true;
  programs._1password-gui = {
    enable = true;
    # Grants mauro the polkit policy that lets 1Password GUI unlock the SSH agent.
    polkitPolicyOwners = [ "mauro" ];
  };

  # nix-ld provides a stub dynamic linker at /lib64/ld-linux-x86-64.so.2 so pre-built
  # generic-linux binaries (e.g. gh copilot, node, etc.) can find glibc and friends.
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc
      openssl
      zlib
      curl
    ];
  };

  # Docker rimosso (non utilizzato): il gruppo docker equivale a root senza password.

  # PostgreSQL di sistema rimosso: ogni progetto usa il proprio services.postgres via devenv
  # (vedi devenv-example/devenv.nix).

  # SSH server with password auth disabled; key-only access enforced.
  # Installato ma NON avviato al boot: si attiva a mano con `nix-ssh-on` (vedi home/programs/zsh.nix).
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [ "mauro" ];
    };
  };
  systemd.services.sshd.wantedBy = pkgs.lib.mkForce [ ];

  # Bans IPs after repeated failed SSH login attempts.
  services.fail2ban.enable = true;

  # Sincronizzazione oraria con systemd-timesyncd (client SNTP minimale, al posto del legacy ntpd)
  # verso i server dell'istituto nazionale INRIM.
  services.timesyncd = {
    enable = true;
    servers = [ "ntp1.inrim.it" "ntp2.inrim.it" ];
  };

  # Solo gli utenti del gruppo wheel (mauro) possono eseguire il binario sudo.
  security.sudo.execWheelOnly = true;

  # CUPS printing with foomatic-db for generic PostScript/PCL driver support.
  services.printing.enable = true;
  services.printing.drivers = [ pkgs.foomatic-db ];

  # Avahi enables mDNS (.local hostnames) and automatic printer discovery for CUPS.
  # Sul laptop NON parte al boot (evita di esporre mDNS sulle reti pubbliche): si attiva a mano
  # con `nix-avahi-on` (vedi home/programs/zsh.nix). Va disattivato anche il socket, altrimenti
  # un client che si collega a /run/avahi-daemon/socket riavvierebbe il demone da solo.
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };
  systemd.services.avahi-daemon.wantedBy = pkgs.lib.mkForce [ ];
  systemd.sockets.avahi-daemon.wantedBy = pkgs.lib.mkForce [ ];

  # udisks2 is the system daemon that lets unprivileged users mount removable drives.
  # udiskie (started per-user by home-manager) calls udisks2 for automounting.
  services.udisks2.enable = true;

  # gvfs provides trash, network shares (SMB/WebDAV), and MTP (Android) to Nautilus.
  services.gvfs.enable = true;

  # Required for GTK theme/font/cursor settings to persist across sessions.
  programs.dconf.enable = true;

  # power-profiles-daemon switches between power-saver/balanced/performance on D-Bus.
  services.power-profiles-daemon.enable = true;

  # Sospensione alla chiusura del coperchio gestita nativamente da systemd-logind, che
  # rileva da sé lo stato "docked" (monitor esterno attivo su /sys/class/drm) e in quel
  # caso ignora l'evento. In precedenza questa logica era delegata a uno script custom
  # in Hyprland (bindl switch:on/off:Lid Switch + polling DRM/hyprctl), rimosso perché
  # fragile: in alcuni casi la sospensione non partiva affatto, lasciando il portatile
  # acceso e surriscaldato a coperchio chiuso.
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "suspend";
    HandleLidSwitchDocked = "ignore";
  };

  # Polkit is required by 1Password GUI and various Wayland/system tools.
  security.polkit.enable = true;

  fonts = {
    enableDefaultPackages = true;
    packages = with pkgs; [
      nerd-fonts.symbols-only    # Icon-only font for terminals
      nerd-fonts.jetbrains-mono  # Primary coding font with Nerd Font icons
      victor-mono                # Cursive italic alternative
      noto-fonts
      noto-fonts-color-emoji
    ];
    fontconfig = {
      defaultFonts = {
        monospace = [ "JetBrainsMono Nerd Font Mono" "JetBrains Mono" ];
        sansSerif = [ "Noto Sans" ];
        serif     = [ "Noto Serif" ];
        emoji     = [ "Noto Color Emoji" ];
      };
      hinting = {
        enable = true;
        # "slight" hinting improves sharpness without distorting letterforms.
        style = "slight";
      };
      antialias = true;
      # RGB subpixel order matches standard LCD panels; improves text clarity.
      subpixel.rgba = "rgb";
      subpixel.lcdfilter = "default";
    };
  };

  environment.systemPackages = with pkgs; [
    # App desktop condivise tra tutti gli utenti
    wget
    curl
    git
    brightnessctl  # Laptop backlight control (used by dms brightness IPC keybindings)
    wl-clipboard
    pamixer             # PulseAudio/PipeWire volume control (used by keybindings)
    brave
    # google-chrome
    openfortivpn
    vlc
    xournalpp
    papirus-icon-theme
    libreoffice
    gimp
    inkscape
    filezilla
    remmina
    system-config-printer
    ghostty
    anydesk
    spotify
  ];

  # Italian keyboard layout; second variant "nodeadkeys" gives a US-style layout as an alt.
  # ctrl:nocaps remaps CapsLock to Ctrl; grp:alt_shift_toggle switches between the two layouts.
  services.xserver.xkb = {
    layout = "it,it";
    variant = ",nodeadkeys";
    options = "ctrl:nocaps,grp:alt_shift_toggle";
  };
  console.keyMap = "it";

  nix = {
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      trusted-users = [ "root" ];
      # Binary caches for nixpkgs, devenv, and nix-community (neovim nightly, etc.).
      substituters = [
        "https://cache.nixos.org"
        "https://devenv.cachix.org"
        "https://nix-community.cachix.org"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--keep-last 3 --delete-old";
    };
  };

  # NixOS ships /bin/sh but not /bin/bash; some third-party scripts hardcode #!/bin/bash.
  system.activationScripts.binbash = {
    text = "ln -sf ${pkgs.bash}/bin/bash /bin/bash";
    deps = [ ];
  };

  system.activationScripts.gdm-faces = {
    text = ''
      for user in mauro; do
        src="/home/$user/.face"
        # Gira come root: ignora symlink e file non dell'utente, altrimenti un utente
        # potrebbe far copiare in una cartella pubblica file riservati (es. .face -> /etc/...).
        if [ -f "$src" ] && [ ! -L "$src" ] && [ "$(stat -c %U "$src")" = "$user" ]; then
          install -Dm644 "$src" "/var/lib/AccountsService/icons/$user"
          dest="/var/lib/AccountsService/users/$user"
          mkdir -p /var/lib/AccountsService/users
          if [ ! -f "$dest" ]; then
            printf '[User]\nIcon=/var/lib/AccountsService/icons/%s\n' "$user" > "$dest"
          else
            # Update only the Icon= line, preserving Session= and other keys written by GDM
            if ${pkgs.gnugrep}/bin/grep -q '^Icon=' "$dest"; then
              ${pkgs.gnused}/bin/sed -i "s|^Icon=.*|Icon=/var/lib/AccountsService/icons/$user|" "$dest"
            else
              ${pkgs.gnused}/bin/sed -i '/^\[User\]/a '"Icon=/var/lib/AccountsService/icons/$user" "$dest"
            fi
          fi
        fi
      done
    '';
  };

  system.stateVersion = "26.05";
}
