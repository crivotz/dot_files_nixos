-- Configurazione Hyprland (Lua) condivisa tra desktop (NIXMAU) e laptop (NIXMAULT).
-- Caricata da hyprland.lua tramite extraLuaFiles (require("hyprland-common")).
-- Le parti specifiche dell'host (monitor, workspace, autostart, bind dedicati)
-- stanno in home/programs/hyprland-{desktop,laptop}.nix.

-----------------------
---- LOOK AND FEEL ----
-----------------------
hl.config({
  general = {
    gaps_in = 5,
    gaps_out = 5,
    border_size = 4,
    col = {
      active_border = "rgba(7aa2f7ff)",
      inactive_border = "rgba(595959aa)",
    },
    layout = "dwindle",
    resize_on_border = true,
  },
  decoration = {
    rounding = 8,
    blur = {
      enabled = true,
      size = 3,
      passes = 1,
    },
    shadow = { enabled = false },
  },
  animations = { enabled = true },
  dwindle = { preserve_split = true },
  misc = {
    force_default_wallpaper = 0,
    disable_hyprland_logo = true,
  },
  input = {
    kb_layout = "it,it",
    kb_variant = ",nodeadkeys",
    kb_options = "grp:alt_shift_toggle,ctrl:nocaps",
    follow_mouse = 1,
    sensitivity = 0,
  },
})

hl.curve("ease", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })

hl.animation({ leaf = "windows",    enabled = true, speed = 5, bezier = "ease" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 5, bezier = "default", style = "popin 80%" })
hl.animation({ leaf = "border",     enabled = true, speed = 8, bezier = "default" })
hl.animation({ leaf = "fade",       enabled = true, speed = 5, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "default" })

---------------------
---- KEYBINDINGS ----
---------------------
local mainMod = "SUPER"

-- Navigazione finestre (vim-style, speculare a sway)
local dirs = {
  { "H", "left", "left" },
  { "J", "down", "down" },
  { "K", "up", "up" },
  { "L", "right", "right" },
}
for _, d in ipairs(dirs) do
  local vim, arrow, dir = d[1], d[2], d[3]
  hl.bind(mainMod .. " + " .. vim,   hl.dsp.focus({ direction = dir }))
  hl.bind(mainMod .. " + " .. arrow, hl.dsp.focus({ direction = dir }))
  -- Spostamento finestre
  hl.bind(mainMod .. " + SHIFT + " .. vim,   hl.dsp.window.move({ direction = dir }))
  hl.bind(mainMod .. " + SHIFT + " .. arrow, hl.dsp.window.move({ direction = dir }))
end

-- Layout
hl.bind(mainMod .. " + F",           hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(mainMod .. " + S",           hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(mainMod .. " + SHIFT + SPACE", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + E",           hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + TAB",         hl.dsp.group.next())
hl.bind(mainMod .. " + SHIFT + TAB", hl.dsp.group.prev())
hl.bind(mainMod .. " + R",           hl.dsp.submap("resize"))

-- Azioni sistema
hl.bind(mainMod .. " + RETURN",      hl.dsp.exec_cmd("ghostty"))
hl.bind(mainMod .. " + N",           hl.dsp.exec_cmd("nautilus"))
hl.bind(mainMod .. " + C",           hl.dsp.exec_cmd("brave"))
hl.bind(mainMod .. " + SHIFT + Q",   hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + C",   hl.dsp.reload_config())
hl.bind(mainMod .. " + SHIFT + E",   hl.dsp.exit())

-- DankMaterialShell
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd("dms ipc call spotlight toggle"))
hl.bind(mainMod .. " + V",     hl.dsp.exec_cmd("dms ipc call clipboard toggle"))
hl.bind(mainMod .. " + M",     hl.dsp.exec_cmd("dms ipc call processlist focusOrToggle"))
hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd("dms ipc call settings focusOrToggle"))

-- Lock screen
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.exec_cmd("dms ipc call lock lock"))

-- 1Password quick access
hl.bind("CTRL + SHIFT + SPACE", hl.dsp.exec_cmd("1password --quick-access"))

-- Screenshot → clipboard
hl.bind(mainMod .. " + P",         hl.dsp.exec_cmd([[grim -g "$(slurp -d)" - | wl-copy]]))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd([[grim -g "$(slurp)" - | wl-copy]]))
hl.bind(mainMod .. " + ALT + P",   hl.dsp.exec_cmd("grim - | wl-copy"))

-- Screenshot a schermo intero → file ~/Pictures/Screenshots/ (+ copia in clipboard).
-- Lo screenshot di un'area (SUPER+SHIFT+S) è definito per host.
hl.bind(mainMod .. " + CTRL + S", hl.dsp.exec_cmd(
  [[bash -c 'mkdir -p ~/Pictures/Screenshots; F=~/Pictures/Screenshots/$(date +%Y%m%d_%H%M%S).png; grim "$F" && wl-copy < "$F"']]
))

-- Tasti speciali tastiera
hl.bind("XF86HomePage",   hl.dsp.exec_cmd("brave"))
hl.bind("XF86Explorer",   hl.dsp.exec_cmd("nautilus"))
hl.bind("XF86Calculator", hl.dsp.exec_cmd("gnome-calculator"))

-- Workspace (il tasto 0 corrisponde al workspace 10)
for i = 1, 10 do
  local key = i % 10
  hl.bind(mainMod .. " + " .. key,           hl.dsp.focus({ workspace = i }))
  hl.bind(mainMod .. " + SHIFT + " .. key,   hl.dsp.window.move({ workspace = i }))
end

-- Mouse: drag floating con Mod+click-sx, resize con Mod+click-dx
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Audio e luminosità via dms
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("dms ipc call audio increment 3"),      { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("dms ipc call audio decrement 3"),      { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("dms ipc call brightness increment 5"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("dms ipc call brightness decrement 5"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("dms ipc call audio mute"),             { locked = true })

-- Submap resize — entra con SUPER+R, esci con Return o Escape
hl.define_submap("resize", function()
  hl.bind("H",     hl.dsp.window.resize({ x = -10, y = 0,   relative = true }), { repeating = true })
  hl.bind("J",     hl.dsp.window.resize({ x = 0,   y = 10,  relative = true }), { repeating = true })
  hl.bind("K",     hl.dsp.window.resize({ x = 0,   y = -10, relative = true }), { repeating = true })
  hl.bind("L",     hl.dsp.window.resize({ x = 10,  y = 0,   relative = true }), { repeating = true })
  hl.bind("left",  hl.dsp.window.resize({ x = -10, y = 0,   relative = true }), { repeating = true })
  hl.bind("down",  hl.dsp.window.resize({ x = 0,   y = 10,  relative = true }), { repeating = true })
  hl.bind("up",    hl.dsp.window.resize({ x = 0,   y = -10, relative = true }), { repeating = true })
  hl.bind("right", hl.dsp.window.resize({ x = 10,  y = 0,   relative = true }), { repeating = true })

  hl.bind("RETURN", hl.dsp.submap("reset"))
  hl.bind("ESCAPE", hl.dsp.submap("reset"))
end)

--------------------------
---- WINDOW RULES ---------
--------------------------
hl.window_rule({ match = { class = "org.gnome.Calculator" }, float = true })
hl.window_rule({ match = { title = ".*About.*" }, float = true })
hl.window_rule({ match = { title = "pop-up" }, float = true })
hl.window_rule({ match = { class = "Spotify" }, workspace = "9 silent" })
