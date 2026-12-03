{ pkgs, lib, ... }:
let
  # Attiva/disattiva eDP-1 in base al coperchio, ma SOLO se esiste già un altro
  # monitor davvero attivo secondo Hyprland (dock) — altrimenti si rischia di
  # restare senza nessun output (dms crasha con "no outputs"). La sospensione
  # vera e propria alla chiusura del coperchio (incluso il rilevamento "docked",
  # per non sospendere quando c'è un monitor esterno) è gestita nativamente da
  # systemd-logind (services.logind.settings.Login in hosts/NIXMAULT/configuration.nix),
  # non da questo script: prima la si delegava a Hyprland via bindl + polling
  # DRM/hyprctl, ma la sospensione a volte non partiva affatto, lasciando il
  # portatile acceso e surriscaldato a coperchio chiuso.
  # Lo stato desiderato viene scritto in monitors-dynamic.lua (caricato dal config
  # sotto) e applicato con `hyprctl reload`, così sopravvive a reload successivi
  # (es. innescati da dms/matugen), a differenza di un semplice `hyprctl keyword`.
  hyprLidSync = pkgs.writeShellScript "hypr-lid-sync" ''
    set -uo pipefail

    STATE_DIR="$HOME/.local/state/hypr"
    DYNAMIC_CONF="$STATE_DIR/monitors-dynamic.lua"
    mkdir -p "$STATE_DIR"

    lid_closed() {
      for state in /proc/acpi/button/lid/*/state; do
        [ -r "$state" ] || continue
        grep -q closed "$state" && return 0
      done
      return 1
    }

    other_monitor_active() {
      hyprctl monitors 2>/dev/null | grep '^Monitor' | grep -qv 'eDP-1'
    }

    if lid_closed && other_monitor_active; then
      desired='hl.monitor({ output = "eDP-1", disabled = true })'
    else
      desired='hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1 })'
    fi

    current=""
    [ -f "$DYNAMIC_CONF" ] && current=$(cat "$DYNAMIC_CONF")

    if [ "$current" != "$desired" ]; then
      echo "$desired" > "$DYNAMIC_CONF"
      hyprctl reload >/dev/null 2>&1

      if [ "$desired" = 'hl.monitor({ output = "eDP-1", disabled = true })' ]; then
        hyprctl dispatch focusmonitor DP-3 >/dev/null 2>&1
        hyprctl dispatch moveworkspacetomonitor 1 DP-3 >/dev/null 2>&1
      else
        hyprctl dispatch moveworkspacetomonitor 1 eDP-1 >/dev/null 2>&1
      fi
    fi
  '';

  # Sync iniziale + ascolto eventi Hyprland (monitor aggiunto/rimosso) al posto di
  # un timeout fisso: reagisce a quando i monitor esterni compaiono davvero,
  # con qualche re-sync ritardato per assorbire negoziazioni lente (dock/hub).
  hyprLidWatch = pkgs.writeShellScript "hypr-lid-watch" ''
    set -uo pipefail

    ${hyprLidSync}

    SOCKET="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"

    ${pkgs.socat}/bin/socat -U - "UNIX-CONNECT:$SOCKET" | while read -r event; do
      case "$event" in
        monitoradded*|monitorremoved*)
          ( sleep 1; ${hyprLidSync}; sleep 2; ${hyprLidSync}; sleep 4; ${hyprLidSync} ) &
          ;;
      esac
    done
  '';
in
{
  # Hyprland ≥ 0.55 usa la configurazione Lua: hyprland.lua ha la precedenza su
  # hyprland.conf. La parte condivisa con il desktop sta in hyprland-common.lua
  # (caricata via extraLuaFiles), qui solo ciò che è specifico del laptop.
  # Se Hyprland rigenera un hyprland.lua di esempio non gestito, va sovrascritto.
  xdg.configFile."hypr/hyprland.lua".force = true;

  # monitors-dynamic.lua (caricato sotto) è scritto a runtime da hyprLidSync e viene
  # applicato da Hyprland in modo sincrono al parsing del config, PRIMA che l'autostart
  # di hyprLidWatch possa risincronizzarlo con lo stato reale di coperchio/monitor
  # esterni. Un "disabled" lasciato lì da una sessione precedente (es. ufficio, coperchio
  # chiuso) sopravvivrebbe quindi a un riavvio a freddo altrove, spegnendo l'unico
  # monitor del portatile prima ancora che lo script possa correggerlo (e mandando in
  # crash dms/quickshell per assenza di output). Per questo il default sicuro va
  # riscritto ad ogni activation, non solo se il file manca: hyprLidSync lo
  # ricalcolerà comunque correttamente non appena Hyprland è avviato.
  home.activation.hyprLidState = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p "$HOME/.local/state/hypr"
    echo 'hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1 })' > "$HOME/.local/state/hypr/monitors-dynamic.lua"
  '';

  wayland.windowManager.hyprland = {
    enable = true;
    xwayland.enable = true;
    # Con programs.hyprland.withUWSM = true la sessione systemd la gestisce UWSM: il target
    # hyprland-session.target di Home Manager va in conflitto con graphical-session.target.
    systemd.enable = false;
    configType = "lua";

    extraLuaFiles."hyprland-common" = ./hyprland-common.lua;

    extraConfig = ''
      -- Laptop monitor layout.
      -- Il portatile viaggia (ufficio con monitor fissi, ma anche clienti con
      -- monitor sconosciuti), quindi il matching è per IDENTITÀ del monitor
      -- (`desc:marca modello seriale`, da `hyprctl monitors -j`) invece che per
      -- nome porta — un nome porta (DP-3/4/5) può finire su un monitor diverso
      -- da quello previsto appena cambia cosa è collegato o l'ordine di attacco.
      --
      -- Postazione ufficio: Philips + 2x Dell P2017H + Dell 1909W in portrait,
      -- tutti matchati per identità (desc) invece che per nome porta.
      hl.monitor({ output = "desc:Philips Consumer Electronics Company PHL 223V5 UK01737032877", mode = "preferred", position = "auto", scale = 1 })
      hl.monitor({ output = "desc:Dell Inc. DELL 1909W 0VHT607PCT0U", mode = "1440x900@60", position = "0x0",   scale = 1, transform = 1 })
      hl.monitor({ output = "desc:Dell Inc. DELL P2017H T1XJV64G0M3T", mode = "1600x900@60", position = "900x0",  scale = 1 })
      hl.monitor({ output = "desc:Dell Inc. DELL P2017H T1XJV64G0EST", mode = "1600x900@60", position = "2500x0", scale = 1 })

      -- Fallback per qualunque monitor non riconosciuto sopra (es. da cliente): auto.
      hl.monitor({ output = "",      mode = "preferred", position = "auto", scale = 1 })
      hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1 })

      -- Stato dinamico di eDP-1 (attivo/disabilitato), gestito da hyprLidSync.
      -- Va DOPO la lista statica sopra così la sua regola per eDP-1 vince.
      local dynamic_monitors = os.getenv("HOME") .. "/.local/state/hypr/monitors-dynamic.lua"
      local f = io.open(dynamic_monitors, "r")
      if f then
        f:close()
        local ok, err = pcall(dofile, dynamic_monitors)
        if not ok then
          hl.exec_cmd("notify-send 'Hyprland' 'monitors-dynamic.lua: " .. tostring(err):gsub("'", "") .. "'")
        end
      end

      hl.config({
        input = {
          touchpad = {
            natural_scroll = true,
            tap_to_click = true,
          },
        },
      })

      -- dms viene avviato dal suo servizio systemd (programs.dms-shell.systemd.enable = true).
      hl.on("hyprland.start", function()
        -- Segnala a UWSM che il compositor è pronto (senza, `uwsm start` non completa).
        hl.exec_cmd("uwsm finalize")
        hl.exec_cmd("syncthing serve --no-browser --logfile=default")
        hl.exec_cmd("wl-paste --watch cliphist store")
        hl.exec_cmd("${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1")
        -- Nixdatifier: app standalone + tray icon (generazioni, update flake, store Nix).
        hl.exec_cmd("nixdatifier --autostart")
        -- Sincronizza subito lo stato di eDP-1 in base al coperchio, poi resta in
        -- ascolto per ri-sincronizzare quando i monitor esterni compaiono/spariscono
        -- (vedi definizione di hyprLidWatch sopra).
        hl.exec_cmd("${hyprLidWatch}")
      end)

      -- Lid switch: hyprLidSync applica/disapplica eDP-1 (idempotente, sopravvive a
      -- reload) SOLO se un altro monitor è già attivo (dock), puramente per il layout
      -- degli output. La sospensione vera e propria (incluso il non-sospendere quando
      -- docked) è gestita da systemd-logind, non da qui — vedi hosts/NIXMAULT/configuration.nix.
      -- Il lock schermo prima di una sospensione reale lo fa già hypridle via before_sleep_cmd.
      hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("${hyprLidSync}"), { locked = true })
      hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("${hyprLidSync}"), { locked = true })

      -- Screenshot area → file ~/Pictures/Screenshots/ (+ copia in clipboard)
      hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd(
        [[bash -c 'mkdir -p ~/Pictures/Screenshots; F=~/Pictures/Screenshots/$(date +%Y%m%d_%H%M%S).png; grimshot save area "$F" && wl-copy < "$F"']]
      ))

      -- Regole finestra specifiche del laptop
      hl.window_rule({ match = { class = "com.mitchellh.ghostty" }, workspace = "2 silent" })
      hl.window_rule({ match = { class = "brave-browser" },         workspace = "3 silent" })
    '';
  };
}
