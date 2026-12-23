-- AeroSpace 0.22 keeps using the size of an unplugged monitor, so floating windows end up
-- partly off screen; only a restart fixes it. When a monitor is plugged in or unplugged,
-- restart AeroSpace and send every window back to the workspace it was on.
local AS = "/opt/homebrew/bin/aerospace "
local BUNDLE = "bobko.aerospace"
local M = {}
local busy = false

local function screenKey()
  local ids = {}
  for _,s in ipairs(hs.screen.allScreens()) do ids[#ids+1] = s:getUUID() or s:name() end
  table.sort(ids)
  return table.concat(ids, ",")
end

-- While AeroSpace is closed nothing is hidden: bring back what sticks out of the screen.
local function clampWindows()
  for _,w in ipairs(hs.window.allWindows()) do
    if w:isStandard() and not w:isMinimized() and not w:isFullScreen() then
      local f, v = w:frame(), (w:screen() or hs.screen.mainScreen()):frame()
      local width, height = math.min(f.w, v.w), math.min(f.h, v.h)
      local x = math.max(v.x, math.min(f.x, v.x + v.w - width))
      local y = math.max(v.y, math.min(f.y, v.y + v.h - height))
      if x ~= f.x or y ~= f.y or width ~= f.w or height ~= f.h then
        w:setFrame({x = x, y = y, w = width, h = height}, 0)
      end
    end
  end
end

local function restore(saved, focused)
  -- Switching workspace hides WezTerm (exec-on-workspace-change), so switch first.
  local cmd = {
    "for i in $(seq 50); do " .. AS .. "list-workspaces --focused && break; sleep .2; done; sleep 1.5",
    AS .. "workspace " .. focused, "sleep 1",
  }
  for _,s in ipairs(saved) do cmd[#cmd+1] = AS .. "move-node-to-workspace --window-id " .. s[1] .. " " .. s[2] end
  M.task = hs.task.new("/bin/bash", function() busy = false end, {"-c", table.concat(cmd, "\n")})
  M.task:start()
end

function M.restart()
  local app = hs.application.get(BUNDLE)
  if busy or not app then return end
  local saved = {}
  for id, ws in (hs.execute(AS .. "list-windows --all --format '%{window-id} %{workspace}'") or ""):gmatch("(%d+) (%w+)") do
    saved[#saved+1] = {id, ws}
  end
  local focused = (hs.execute(AS .. "list-workspaces --focused") or ""):match("%w+")
  if not focused or focused == "wezhidden" then focused = "1" end
  busy = true
  app:kill()
  local tries = 0
  M.wait = hs.timer.doEvery(.2, function()
    tries = tries + 1
    if app:isRunning() then
      if tries == 25 then app:kill9() end
      if tries < 50 then return end
    end
    M.wait:stop()
    pcall(clampWindows)
    hs.execute("/usr/bin/open -g -b " .. BUNDLE)
    restore(saved, focused)
  end)
end

-- Screen events come in bursts: wait until they settle, and ignore resolution changes.
local last = screenKey()
M.settle = hs.timer.delayed.new(3, function()
  if busy then M.settle:start() return end
  local now = screenKey()
  if now ~= last then last = now; M.restart() end
end)
M.watcher = hs.screen.watcher.new(function() M.settle:start() end):start()

return M
