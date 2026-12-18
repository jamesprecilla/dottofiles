-- Accenti automatici: vocale + ' → vocale accentata (e' → è, perche' → perché, citta' → città).
--   * Non tocca: po' / mo' / be', le parole aperte da ' ('ciao'), le app in SKIP_APPS.
--   * Se dopo l'accento scrivi una lettera (you're, l'acqua...), torna all'apostrofo.
--   * '' subito dopo un accento → torna a vocale + '.
--   * Ctrl+Alt+A accende/spegne.

local SKIP_APPS = { ["Code"] = true, ["Navicat Premium"] = true, ["Bruno"] = true }
local KEEP = { po = true, mo = true, be = true }
local GRAVE = { a = "à", e = "è", i = "ì", o = "ò", u = "ù" }
local MARK = 0x41434345 -- tags our own synthetic events

local enabled = true
local word = ""          -- letters typed since the last word boundary
local before = ""        -- the boundary char right before the word
local converted = nil    -- { vowel = "e", accented = "è" } right after a conversion

local function accentFor(w, v)
  local lower = v:lower()
  local acc = GRAVE[lower]
  if lower == "e" then
    local lw = w:lower()
    if lw == "n" or lw == "s" or lw:match("ch$") or lw:match(".tr$") then acc = "é" end
  end
  if v ~= lower then acc = acc:upper() end
  return acc
end

local function post(chars, backspaces)
  local evs = {}
  for _ = 1, backspaces or 0 do
    evs[#evs + 1] = hs.eventtap.event.newKeyEvent({}, "delete", true)
    evs[#evs + 1] = hs.eventtap.event.newKeyEvent({}, "delete", false)
  end
  for _, c in utf8.codes(chars) do
    local ch = utf8.char(c)
    local d = hs.eventtap.event.newKeyEvent({}, "a", true); d:setUnicodeString(ch)
    local u = hs.eventtap.event.newKeyEvent({}, "a", false); u:setUnicodeString(ch)
    evs[#evs + 1] = d; evs[#evs + 1] = u
  end
  for _, e in ipairs(evs) do
    e:setProperty(hs.eventtap.event.properties.eventSourceUserData, MARK)
    e:post()
  end
end

local function reset(boundary) word = ""; before = boundary or ""; converted = nil end

local function onKey(e)
  if not enabled then return false end
  if e:getProperty(hs.eventtap.event.properties.eventSourceUserData) == MARK then return false end
  local f = e:getFlags()
  if f.cmd or f.ctrl or f.alt then reset(); return false end
  local app = hs.application.frontmostApplication()
  if app and SKIP_APPS[app:name()] then return false end

  local code = e:getKeyCode()
  if code == hs.keycodes.map["delete"] then
    word = word:sub(1, -2); converted = nil; return false
  end
  local ch = e:getCharacters(true) or ""
  if ch == "" then reset(); return false end -- arrows, function keys...

  if converted then
    local c = converted; converted = nil
    if ch == "'" then post(c.vowel .. "'", 1); reset("'"); return true end
    if ch:match("^%a$") then post(c.vowel .. "'" .. ch, 1); word = ch; before = "'"; return true end
  end

  if ch == "'" then
    local last = word:sub(-1)
    if word ~= "" and last:match("[aeiouAEIOU]") and before ~= "'" and not KEEP[word:lower()] then
      local acc = accentFor(word:sub(1, -2), last)
      post(acc, 1)
      converted = { vowel = last, accented = acc }
      word = ""; before = ""
      return true
    end
    reset("'"); return false
  end

  if ch:match("^%a$") then word = word .. ch else reset(ch) end
  return false
end

AccentsTap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, onKey):start()
AccentsMouse = hs.eventtap.new({ hs.eventtap.event.types.leftMouseDown }, function() reset(); return false end):start()

hs.hotkey.bind({ "ctrl", "alt" }, "a", function()
  enabled = not enabled; reset()
  hs.alert.show(enabled and "Accenti automatici: ON" or "Accenti automatici: OFF")
end)
