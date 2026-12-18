-- One control per WezTerm window. Native minimization preserves the terminal.
local controls = {}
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
      if not small and not restoring and not app:isHidden() and w:isVisible() then b.frame = w:frame() end
      if small or w:isVisible() then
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

-- Mouse front button (Karabiner -> hammerspoon://wez-toggle): WezTerm on screen -> hide it
-- (like Cmd+H: instant, no minimize animation); otherwise show it, restore any minimized
-- window and bring WezTerm forward.
-- AeroSpace parks windows of other workspaces in the bottom-right corner.
local function parked(w)
  local f, s = w:frame(), (w:screen() or hs.screen.mainScreen()):fullFrame()
  return f.x >= s.x + s.w - 10
end

local function toggleAll()
  local app = hs.application.get("com.github.wez.wezterm")
  if not app then hs.application.launchOrFocusByBundleID("com.github.wez.wezterm") return end
  -- Hide whenever a WezTerm window is on screen, even if another app has the focus.
  if not app:isHidden() then
    for _,w in ipairs(app:allWindows()) do
      if w:isStandard() and not w:isMinimized() and w:isVisible() and not parked(w) then app:hide() return end
    end
  end
  app:unhide()
  -- While hidden it did not follow the AeroSpace workspace (aerospace.toml): bring it here.
  local AS = "/opt/homebrew/bin/aerospace "
  local ws = (hs.execute(AS .. "list-workspaces --focused") or ""):gsub("%s+$", "")
  if ws ~= "" then
    for _,w in ipairs(app:allWindows()) do
      if w:isStandard() then hs.execute(AS .. "move-node-to-workspace --window-id " .. w:id() .. " " .. ws) end
    end
  end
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
hs.urlevent.bind("wez-toggle", toggleAll)

-- Mouse wheel click (Karabiner -> hammerspoon://wez-layout): with a WezTerm window on screen,
-- cycle it: your size -> right half -> whole screen -> your size (still floating, not macOS
-- full screen). With no WezTerm window on screen it stays a normal middle click.
local function near(a, b) return math.abs(a.x-b.x) < 8 and math.abs(a.y-b.y) < 8 and math.abs(a.w-b.w) < 8 and math.abs(a.h-b.h) < 8 end
local custom = {}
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
  local half = {x = vf.x + vf.w / 2, y = vf.y, w = vf.w / 2, h = vf.h}
  local full = {x = vf.x, y = vf.y, w = vf.w, h = vf.h}
  local id = w:id()
  if near(f, full) then
    w:setFrame(custom[id] or half, 0)
  elseif near(f, half) then
    w:setFrame(full, 0)
  else
    custom[id] = f
    w:setFrame(half, 0)
  end
end)

-- AeroSpace resizes WezTerm's floating windows to tile frames when the app is unhidden
-- (one window = full screen). Remember each frame on hide, put it back on unhide.
local function restoreFrames()
  for _,b in pairs(controls) do
    if b.beforeHide and not b.window:isMinimized() then b.window:setFrame(b.beforeHide, 0) end
  end
end
local appWatcher = hs.application.watcher.new(function(_, event, app)
  if not app or app:bundleID() ~= "com.github.wez.wezterm" then return end
  if event == hs.application.watcher.hidden then
    for _,b in pairs(controls) do b.beforeHide = b.frame end
  elseif event == hs.application.watcher.unhidden then
    restoring = true
    hs.timer.doAfter(.2, restoreFrames)
    hs.timer.doAfter(.7, function() restoreFrames(); restoring = false end)
  end
end):start()

return {timer=hs.timer.doEvery(.15,update),controls=controls,toggleAll=toggleAll,appWatcher=appWatcher}
