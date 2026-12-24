-- One control per WezTerm window. Native minimization preserves the terminal.
local controls = {}
-- AeroSpace parks windows of other workspaces in the bottom-right corner. How much stays
-- visible depends on the display: 40 px on the MacBook's own screen.
local function parked(w)
  local f, s = w:frame(), (w:screen() or hs.screen.mainScreen()):fullFrame()
  return f.x >= s.x + s.w - 50 and f.y >= s.y + s.h - 80
end
local restoring = false
local function clamp(v, lo, hi) return math.max(lo, math.min(v, hi)) end
local function place(p, screen, size)
  local f = screen:frame()
  return {x=clamp(p.x, f.x, f.x+f.w-size), y=clamp(p.y, f.y, f.y+f.h-size)}
end

local function draw(b, collapsed)
  local c = b.canvas
  local n = collapsed and 50 or 24
  c:size({w=n,h=n})
  c:replaceElements({
    type="circle", action="strokeAndFill", strokeWidth=1,
    strokeColor={hex="#8995ad",alpha=.85}, fillColor={hex="#171c29",alpha=.94},
    trackMouseDown=true, trackMouseUp=true
  },{
    type="text", text=collapsed and ">_" or "−", textAlignment="center",
    textFont="Menlo-Bold", textSize=collapsed and 21 or 17,
    textColor={hex="#96efda"}, frame={x=0,y=collapsed and 10 or 1,w=n,h=n},
    trackMouseDown=true, trackMouseUp=true
  })
end

local function toggle(b)
  local w = b.window
  if w:isMinimized() then
    w:unminimize()
    if b.saved and w:frame() ~= b.saved then w:setFrame(b.saved,0) end
    w:focus()
  else
    b.saved = w:frame()
    w:minimize()
  end
end

local function create(w)
  local b = {window=w, canvas=hs.canvas.new({x=0,y=0,w=24,h=24})}
  b.canvas:level("modalPanel"):behavior({"canJoinAllSpaces","fullScreenAuxiliary"})
  b.canvas:mouseCallback(function(c, event)
    if event ~= "mouseDown" or b.drag then return end
    local start, origin = hs.mouse.absolutePosition(), c:topLeft()
    local moved = false
    b.drag = hs.timer.doEvery(1/60, function()
      local p = hs.mouse.absolutePosition()
      local dx, dy = p.x-start.x, p.y-start.y
      moved = moved or dx*dx+dy*dy > 16
      if moved and b.small then
        b.pos = place({x=origin.x+dx,y=origin.y+dy},hs.mouse.getCurrentScreen(),50)
        c:topLeft(b.pos)
      end
      if not hs.mouse.getButtons().left then
        b.drag:stop()
        b.drag = nil
        if not moved then toggle(b) end
      end
    end)
  end)
  return b
end

-- True once every window was sent to "wezhidden"; false again as soon as one is seen on screen.
local offscreen = false
local function update()
  local app = hs.application.get("com.github.wez.wezterm")
  local live = {}
  for _,w in ipairs(app and app:allWindows() or {}) do
    local id = w:id()
    if id and w:isStandard() then
      live[id] = true
      local b = controls[id] or create(w)
      controls[id] = b
      local small, c = w:isMinimized(), b.canvas
      if not small and not restoring and not app:isHidden() and w:isVisible() and not parked(w) then
        b.frame = w:frame()
        offscreen = false
      end
      if small or (w:isVisible() and not parked(w)) then
        local f = (small and b.saved) or w:frame()
        local screen = w:screen() or hs.screen.mainScreen()
        if small ~= b.small then
          b.small = small
          draw(b, small)
          if small and not b.pos then b.pos = place({x=f.x+f.w-50,y=f.y},screen,50) end
          c:hide()
        end
        if not b.drag then
          local p = small and b.pos or place({x=f.x+f.w-28,y=f.y-12},screen,24)
          if small and not hs.screen.find(hs.geometry.point(p)) then
            b.pos = place(p,screen,50)
            p = b.pos
          end
          c:topLeft(p)
        end
        if not c:isShowing() then c:show(.14) end
      else c:hide() end
    end
  end
  for id,b in pairs(controls) do
    if not live[id] then
      if b.drag then b.drag:stop() end
      b.canvas:delete()
      controls[id] = nil
    end
  end
end
update()

-- Mouse front button (Karabiner -> hammerspoon://wez-toggle): WezTerm on screen -> hide it,
-- otherwise show it on the active workspace, restore any minimized window and focus it.
-- Hiding moves the windows to the AeroSpace workspace "wezhidden" (never shown) instead of
-- Cmd+H: AeroSpace keeps their frame, while after Cmd+H it lays them out as tiles for an
-- instant (one window = full screen) and macOS may focus another app and switch workspace.
--
-- Every AeroSpace command, even a query, waits for the frontmost app and the windows on screen
-- (measured: 30 ms, but 2 s with a frozen app). So: one command per action, run in the
-- background, and the focused workspace comes from "aerospace subscribe" instead of a query.
local AS = "/opt/homebrew/bin/aerospace"
local HIDDEN = "wezhidden"
local tasks = {}        -- keeps running tasks and timers from being garbage collected
local focused, current  -- focused workspace; the last one that was not "wezhidden"
local target            -- workspace WezTerm was last shown on
local busy, queued      -- running action and the next one: "show", "hide" or "auto" (workspace switch)

local function move(ws, follow, done)
  local cmd = {}
  for id in pairs(controls) do
    cmd[#cmd+1] = ("%s move-node-to-workspace %s --window-id %d '%s' </dev/null &"):format(AS, follow and "--focus-follows-window" or "", id, ws)
  end
  cmd[#cmd+1] = "wait"
  tasks.move = hs.task.new("/bin/bash", function() tasks.guard:stop(); done() end, {"-c", table.concat(cmd, "\n")})
  tasks.guard = hs.timer.doAfter(10, function() tasks.move:terminate() end)
  if not tasks.move:start() then tasks.guard:stop(); done() end
end

local function reveal(app)
  local first
  for _,w in ipairs(app:allWindows()) do
    if w:isStandard() then
      if w:isMinimized() then
        w:unminimize()
        local b = controls[w:id()]
        if b and b.saved and w:frame() ~= b.saved then w:setFrame(b.saved,0) end
      end
      first = first or w
    end
  end
  app:activate(true)
  if first then first:focus() end
end

-- One action at a time, so hiding on a workspace switch and Alt+D cannot overlap.
local function run(action)
  busy = action
  local function done()
    busy = nil
    local next = queued
    queued = nil
    if next then run(next) end
  end
  if action ~= "show" then
    target = nil
    move(HIDDEN, false, function() offscreen = true; done() end)
    return
  end
  local app = hs.application.get("com.github.wez.wezterm")
  if not app then done() return end
  app:unhide()
  update()
  local ws = current or (hs.execute(AS .. " list-workspaces --focused") or ""):match("%S+") or "1"
  target, offscreen = ws, false
  -- "wezhidden" itself can end up on screen (WezTerm focused while hidden, monitor unplugged):
  -- then the focus has to go back to the real workspace together with the window.
  move(ws, focused == HIDDEN, function()
    -- Do not pull the user back if they switched workspace in the meantime.
    if current == nil or current == ws then reveal(app) end
    done()
  end)
end

local function toggleAll()
  if not hs.application.get("bobko.aerospace") then  -- ../wm lesto: it has its own panel (same as Alt+D)
    hs.distributednotifications.post("com.james.lesto", "panel")
    return
  end
  local app = hs.application.get("com.github.wez.wezterm")
  if not app then hs.application.launchOrFocusByBundleID("com.github.wez.wezterm") return end
  if busy then
    -- Pressed right after a workspace switch: show WezTerm once it is hidden. Pressed again
    -- while the first press is still running: ignore, or it would undo it.
    if busy == "auto" then queued = "show" end
    return
  end
  if focused ~= HIDDEN and not app:isHidden() then
    for _,w in ipairs(app:allWindows()) do
      if w:isStandard() and not w:isMinimized() and w:isVisible() and not parked(w) then run("hide") return end
    end
  end
  run("show")
end

-- Hide WezTerm on every workspace switch.
local function workspaceChanged(prev, ws)
  focused = ws
  if ws == HIDDEN then return end
  current = ws
  if prev == ws or ws == target or not next(controls) then return end
  if busy then
    queued = busy == "show" and "auto" or nil
  elseif not offscreen then
    run("auto")
  end
end

local function listen()
  if not hs.application.get("bobko.aerospace") then  -- e.g. while Lesto is in use (../wm)
    tasks.retry = hs.timer.doAfter(3, listen)
    return
  end
  local buf = ""
  tasks.sub = hs.task.new(AS, function()
    tasks.retry = hs.timer.doAfter(1, listen)  -- AeroSpace closed or restarted
  end, function(_, out)
    buf = buf .. (out or "")
    while true do
      local line, rest = buf:match("^([^\n]*)\n(.*)$")
      if not line then return true end
      buf = rest
      local ok, e = pcall(hs.json.decode, line)
      if ok and e and e.workspace then workspaceChanged(e.prevWorkspace, e.workspace) end
    end
  end, {"subscribe", "focused-workspace-changed"})
  tasks.sub:start()
end
listen()
hs.urlevent.bind("wez-toggle", toggleAll)

-- Mouse wheel click (Karabiner -> hammerspoon://wez-layout): with a WezTerm window on screen,
-- switch it between the right third and the whole screen (still floating, not macOS full
-- screen). With no WezTerm window on screen it stays a normal middle click.
local function near(a, b) return math.abs(a.x-b.x) < 8 and math.abs(a.y-b.y) < 8 and math.abs(a.w-b.w) < 8 and math.abs(a.h-b.h) < 8 end
hs.urlevent.bind("wez-layout", function()
  local app = hs.application.get("com.github.wez.wezterm")
  local w
  if app and not app:isHidden() then
    local fw = app:focusedWindow()
    if fw and fw:isStandard() and not fw:isMinimized() and not parked(fw) then w = fw end
    for _,x in ipairs(app:allWindows()) do
      if not w and x:isStandard() and not x:isMinimized() and x:isVisible() and not parked(x) then w = x end
    end
  end
  if not w then hs.eventtap.otherClick(hs.mouse.absolutePosition(), 0, 2) return end
  local vf, f = (w:screen() or hs.screen.mainScreen()):frame(), w:frame()
  local third = {x = vf.x + vf.w * 2 / 3, y = vf.y, w = vf.w / 3, h = vf.h}
  local full = {x = vf.x, y = vf.y, w = vf.w, h = vf.h}
  w:setFrame(near(f, third) and full or third, 0)
end)

-- AeroSpace resizes WezTerm's floating windows to tile frames when the app is unhidden
-- (one window = full screen). Remember each frame on hide, put it back on unhide.
local function restoreFrames()
  for _,b in pairs(controls) do
    local w = b.beforeHide and not b.window:isMinimized() and b.window
    if w and w:frame() ~= b.beforeHide then w:setFrame(b.beforeHide, 0) end
  end
end
local appWatcher = hs.application.watcher.new(function(_, event, app)
  if not app or app:bundleID() ~= "com.github.wez.wezterm" then return end
  if event == hs.application.watcher.hidden then
    for _,b in pairs(controls) do b.beforeHide = b.frame end
  elseif event == hs.application.watcher.unhidden then
    -- Right away and then every 20 ms, so AeroSpace's resize barely shows.
    restoring = true
    restoreFrames()
    local n = 0
    local t
    t = hs.timer.doEvery(.02, function()
      restoreFrames()
      n = n + 1
      if n >= 35 then t:stop(); restoring = false end
    end)
  end
end):start()

-- Redraw on WezTerm window events instead of polling it every 0.15 s: each poll is a blocking
-- accessibility call on the thread that also runs the hotkeys, so a busy WezTerm made the
-- launcher (Cmd+Space) lag. A slow timer catches anything the events miss.
local pending = false
local function soon()
  if pending then return end
  pending = true
  hs.timer.doAfter(.03, function() pending = false; update() end)
end
local wf = hs.window.filter.new(false):setAppFilter("WezTerm", {})
wf:subscribe({
  hs.window.filter.windowCreated, hs.window.filter.windowDestroyed,
  hs.window.filter.windowMoved, hs.window.filter.windowMinimized,
  hs.window.filter.windowUnminimized, hs.window.filter.windowHidden,
  hs.window.filter.windowUnhidden, hs.window.filter.windowVisible,
  hs.window.filter.windowNotVisible, hs.window.filter.windowFocused,
}, soon)

return {timer=hs.timer.doEvery(3,update),filter=wf,controls=controls,toggleAll=toggleAll,appWatcher=appWatcher,tasks=tasks,
  state=function() return {focused=focused,current=current,target=target,busy=busy,queued=queued,offscreen=offscreen} end}
