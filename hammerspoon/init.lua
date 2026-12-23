require("hs.ipc")
require("hs.http")
-- Cap how long a busy app (e.g. WezTerm under heavy output) can freeze Hammerspoon on an
-- accessibility call: wez-bubble polls WezTerm every 0.15 s on the same thread as the hotkeys.
hs.window.timeout(0.5)
-- Launcher: Cmd+Space (Spotlight hotkey 64 disabled via defaults com.apple.symbolichotkeys) or Alt+Space opens a search bar.
--   * every Spotlight alias app in /Applications (hb, unm, opm, ...) is listed automatically
--   * the apps in APPS below, under a short name
--   * "img <query>" searches Google Images (more prefixes in WEB)
--   * "lig <minuti>" switches the light off after that many minutes (more in ARGS)
--   * "lig min" / "lig max" set the light to minimum / maximum brightness (more in CMDS)
--   * "display" opens a System Settings pane (more in SETTINGS)
--   * "rotate" toggles the external monitor between landscape and portrait (more in ACTIONS)

local APPS = {
  { "navicat",  "/Applications/Navicat Premium.app" },
  { "code",     "/Applications/Visual Studio Code.app" },
  { "wezterm",  "/Applications/WezTerm.app" },
  { "finder",   "/System/Library/CoreServices/Finder.app" },
  { "settings", "/System/Applications/System Settings.app" },
  { "spotify",  "/Applications/Spotify.app" },
  { "bruno",    "/Applications/Bruno.app" },
  { "whatsapp", "/Applications/WhatsApp.app" },
  { "activity", "/System/Applications/Utilities/Activity Monitor.app" },
  { "chrome",   "/Applications/Google Chrome.app" },
  { "teams",    "/Applications/Microsoft Teams.app" },
  { "firefox",  "/Applications/Firefox Developer Edition.app" },
  { "lens",     "/Applications/Freelens.app" },
  { "1pass",    "/Applications/1Password.app" },
  { "excel",    "/Applications/Microsoft Excel.app" },
  { "mail",     "/System/Applications/Mail.app" },
  { "tailscale", "/Applications/Tailscale.app" },
  { "vpn",      "/Applications/OpenVPN Connect.app" },
  { "torrent",  "/Applications/uTorrent Web.app" },
  { "drawio",   "/Applications/draw.io.app" },
  { "telegram", "/Applications/Telegram.app" },
}

-- prefix -> { label, search URL (query appended), URL when no query }
local WEB = {
  img = { "Cerca immagini", "https://www.google.com/search?udm=2&q=", "https://www.google.com/imghp" },
}

-- prefix -> { label (%s = the number), command run with the number as its argument }
local ARGS = {
  lig = { "Spegni la luce tra %s min", os.getenv("HOME") .. "/.local/bin/lig" },
}

-- name -> { description, command, argument }
local CMDS = {
  { "lig min", "Luce al minimo", os.getenv("HOME") .. "/.local/bin/lig", "min" },
  { "lig max", "Luce al massimo", os.getenv("HOME") .. "/.local/bin/lig", "max" },
}

-- name -> { description, function run when picked }
local DP = "/opt/homebrew/bin/displayplacer"

-- Toggles the external monitor between landscape and portrait with displayplacer
-- (hs.screen:rotate does nothing on this setup).
local function rotateExternal()
  local list = hs.execute(DP .. " list") or ""
  local id, rot
  for chunk in list:gmatch("Persistent screen id: [^\n]+.-\nRotation: %d+") do
    if chunk:find("external screen") then
      id = chunk:match("Persistent screen id: (%S+)")
      rot = tonumber(chunk:match("Rotation: (%d+)$"))
      break
    end
  end
  if not id then hs.alert.show("Nessun monitor esterno") return end
  local deg = (rot == 0) and 90 or 0
  local res = (deg == 90) and "1080x1920" or "1920x1080"
  hs.task.new(DP, function(code, _, err)
    hs.alert.show(code == 0 and ("Monitor ruotato a " .. deg .. "°") or ("Errore: " .. err))
  end, { "id:" .. id .. " res:" .. res .. " hz:60 color_depth:8 scaling:off origin:(0,0) degree:" .. deg }):start()
end

-- name -> { description, System Settings pane URL }
local SETTINGS = {
  { "display", "Impostazioni Display", "x-apple.systempreferences:com.apple.Displays-Settings.extension" },
}

local ACTIONS = {
  { "coder", "Apri Coder sul Mac mini", function() hs.urlevent.openURL("http://100.115.194.118:7080/") end },
  { "rotate", "Rotate the external monitor (landscape ↔ portrait)", rotateExternal },
}

local iconCache, descCache = {}, {}

local function icon(path)
  if iconCache[path] == nil then iconCache[path] = hs.image.iconForFile(path) or false end
  return iconCache[path] or nil
end

-- What an alias app does: its URL, or its first comment/line.
local function appletDesc(path)
  if descCache[path] == nil then
    local out = hs.execute("/usr/bin/osadecompile '" .. path .. "/Contents/Resources/Scripts/main.scpt' 2>/dev/null") or ""
    descCache[path] = out:match('open location "([^"]+)"')
      or out:match("^%s*%-%-%s*([^\n]+)")
      or "script"
  end
  return descCache[path]
end

-- Rebuilt on every open, so a new alias app shows up without reloading.
local function buildItems()
  local items = {}
  for _, a in ipairs(APPS) do
    table.insert(items, { text = a[1], subText = a[2]:match("([^/]+)%.app$"), path = a[2], image = icon(a[2]) })
  end
  for file in hs.fs.dir("/Applications") do
    local name = file:match("^(.+)%.app$")
    local path = "/Applications/" .. file
    if name and hs.fs.attributes(path .. "/Contents/Resources/Scripts/main.scpt") then
      table.insert(items, { text = name, subText = appletDesc(path), path = path, image = icon(path) })
    end
  end
  for _, a in ipairs(SETTINGS) do
    table.insert(items, { text = a[1], subText = a[2], url = a[3], image = icon("/System/Applications/System Settings.app") })
  end
  for _, a in ipairs(ACTIONS) do
    table.insert(items, { text = a[1], subText = a[2], action = a[1] })
  end
  for _, c in ipairs(CMDS) do
    table.insert(items, { text = c[1], subText = c[2], cmd = c[3], arg = c[4] })
  end
  for prefix, w in pairs(WEB) do
    table.insert(items, { text = prefix, subText = w[1] .. " (" .. prefix .. " <testo>)", url = w[3] })
  end
  return items
end

local items = {}

local function rank(q, item)
  local n = item.text:lower()
  if n == q then return 0 end
  if n:sub(1, #q) == q then return 1 end
  if n:find(q, 1, true) then return 2 end
  if (item.subText or ""):lower():find(q, 1, true) then return 3 end
end

local function choicesFor(query)
  local q = query:lower():gsub("^%s+", "")
  local prefix, rest = q:match("^(%S+)%s+(.+)$")
  if prefix and WEB[prefix] then
    local w, text = WEB[prefix], query:gsub("^%s*%S+%s+", "")
    return { { text = w[1] .. ": " .. text, subText = "Google", url = w[2] .. hs.http.encodeForQuery(text) } }
  end
  local n = rest and rest:match("^(%d+)%s*$")
  if prefix and ARGS[prefix] and n then
    local a = ARGS[prefix]
    return { { text = a[1]:format(n), subText = prefix .. " " .. n, cmd = a[2], arg = n } }
  end
  if q == "" then return items end
  local out = {}
  for _, it in ipairs(items) do
    local r = rank(q, it)
    if r then table.insert(out, { r = r, it = it }) end
  end
  table.sort(out, function(a, b)
    if a.r ~= b.r then return a.r < b.r end
    if #a.it.text ~= #b.it.text then return #a.it.text < #b.it.text end
    return a.it.text < b.it.text
  end)
  local res = {}
  for i, o in ipairs(out) do res[i] = o.it end
  return res
end

local chooser = hs.chooser.new(function(choice)
  if not choice then return end
  if choice.action then
    for _, a in ipairs(ACTIONS) do if a[1] == choice.action then a[3]() end end
  elseif choice.cmd then
    hs.task.new(choice.cmd, function(_, out, err)
      hs.alert.show(((out ~= "" and out) or err or ""):gsub("%s+$", ""))
    end, { choice.arg }):start()
  elseif choice.url then
    -- /usr/bin/open, not hs.urlevent.openURL: that one rejects URLs without "://" (x-apple.systempreferences:...)
    hs.task.new("/usr/bin/open", nil, { choice.url }):start()
  else
    hs.task.new("/usr/bin/open", nil, { choice.path }):start()
  end
end)
chooser:placeholderText("Cerca… (img <testo> per le immagini)")
chooser:searchSubText(false)
chooser:queryChangedCallback(function(q) chooser:choices(choicesFor(q)) end)

local function toggle()
  if chooser:isVisible() then chooser:hide() return end
  items = buildItems()
  chooser:query("")
  chooser:choices(items)
  chooser:show()
end
hs.hotkey.bind({ "cmd" }, "space", toggle)
hs.hotkey.bind({ "alt" }, "space", toggle)
hs.hotkey.bind({ "cmd" }, "5", function() hs.urlevent.openURL("macshot://capture-last") end)

-- Reload when this file changes (watch the real dotfiles folder, not the symlink).
local here = hs.fs.pathToAbsolute(hs.configdir .. "/init.lua"):match("(.*/)")
ConfigWatcher = hs.pathwatcher.new(here, function(files)
  for _, f in ipairs(files) do if f:match("%.lua$") then hs.reload() return end end
end):start()

-- Accenti automatici (vocale + ' → è/à/ò...), see accents.lua
dofile(here .. "accents.lua")

hs.autoLaunch(true)
hs.alert.show("Launcher pronto (⌘Space)")

-- For testing from the terminal: hs -c 'Launcher.test("hb")'
Launcher = { run = function(name) for _, a in ipairs(ACTIONS) do if a[1] == name then a[3]() end end end, test = function(q)
  items = buildItems()
  local t = {}
  for i, c in ipairs(choicesFor(q)) do if i > 5 then break end t[#t + 1] = c.text .. " | " .. (c.subText or "") .. " | " .. (c.url or c.path or c.cmd or c.action) end
  return table.concat(t, "\n")
end }

WezBubble = dofile(os.getenv("HOME") .. "/personal/dottofiles/hammerspoon/wez-bubble.lua")
AeroUnstick = dofile(here .. "aerospace-unstick.lua")
AeroMonitors = dofile(here .. "aerospace-monitors.lua")
