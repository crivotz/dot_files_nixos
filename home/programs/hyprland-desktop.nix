{ pkgs, ... }:
{
  # Hyprland ≥ 0.55 usa la configurazione Lua: hyprland.lua ha la precedenza su
  # hyprland.conf. La parte condivisa con il laptop sta in hyprland-common.lua
  # (caricata via extraLuaFiles), qui solo ciò che è specifico del desktop.
  # Se Hyprland rigenera un hyprland.lua di esempio non gestito, va sovrascritto.
  xdg.configFile."hypr/hyprland.lua".force = true;

  wayland.windowManager.hyprland = {
    enable = true;
    xwayland.enable = true;
    # Con programs.hyprland.withUWSM = true la sessione systemd la gestisce UWSM: il target
    # hyprland-session.target di Home Manager va in conflitto con graphical-session.target.
    systemd.enable = false;
    configType = "lua";

    extraLuaFiles."hyprland-common" = ./hyprland-common.lua;

    extraConfig = ''
      -- Desktop monitor layout: due schermi 2560×1440 affiancati.
      -- Run `hyprctl monitors` o `wdisplays` per confermare i nomi dei connettori.
      hl.monitor({ output = "DP-1", mode = "2560x1440@60", position = "0x0",    scale = 1 })
      hl.monitor({ output = "DP-2", mode = "2560x1440@60", position = "2560x0", scale = 1 })
      hl.monitor({ output = "",     mode = "preferred",    position = "auto",   scale = 1 })

      hl.workspace_rule({ workspace = "1", monitor = "DP-1", default = true })
      hl.workspace_rule({ workspace = "2", monitor = "DP-2", default = true })

      -- Nessun touchpad sul desktop.

      -- dms viene avviato dal suo servizio systemd (programs.dms-shell.systemd.enable = true).
      hl.on("hyprland.start", function()
        -- Segnala a UWSM che il compositor è pronto (senza, `uwsm start` non completa).
        hl.exec_cmd("uwsm finalize")
        hl.exec_cmd("syncthing serve --no-browser --logfile=default")
        hl.exec_cmd("wl-paste --watch cliphist store")
        hl.exec_cmd("${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1")
        -- Nixdatifier: app standalone + tray icon (generazioni, update flake, store Nix).
        hl.exec_cmd("nixdatifier --autostart")
      end)

      -- Screenshot area → file ~/Pictures/Screenshots/ (+ copia in clipboard)
      hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd(
        [[bash -c 'mkdir -p ~/Pictures/Screenshots; F=~/Pictures/Screenshots/$(date +%Y%m%d_%H%M%S).png; grim -g "$(slurp)" "$F" && wl-copy < "$F"']]
      ))

      -- Regole finestra specifiche del desktop
      hl.window_rule({ match = { class = "brave-browser" },          workspace = "1 silent" })
      hl.window_rule({ match = { class = "com.mitchellh.ghostty" },  workspace = "2 silent" })
    '';
  };
}
