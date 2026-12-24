require("hs.ipc")
-- Cap how long a busy app (e.g. WezTerm under heavy output) can freeze Hammerspoon on an
-- accessibility call: wez-bubble polls WezTerm every 0.15 s on the same thread as the hotkeys.
hs.window.timeout(0.5)

-- Reload when this file changes (watch the real dotfiles folder, not the symlink).
local here = hs.fs.pathToAbsolute(hs.configdir .. "/init.lua"):match("(.*/)")
ConfigWatcher = hs.pathwatcher.new(here, function(files)
  for _, f in ipairs(files) do if f:match("%.lua$") then hs.reload() return end end
end):start()

-- Accenti automatici (vocale + ' → è/à/ò...), see accents.lua
dofile(here .. "accents.lua")

hs.autoLaunch(true)

WezBubble = dofile(os.getenv("HOME") .. "/personal/dottofiles/hammerspoon/wez-bubble.lua")
AeroUnstick = dofile(here .. "aerospace-unstick.lua")
AeroMonitors = dofile(here .. "aerospace-monitors.lua")
