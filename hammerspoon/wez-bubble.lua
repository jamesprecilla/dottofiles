-- One control per WezTerm window. Native minimization preserves the terminal.
local controls = {}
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
return {timer=hs.timer.doEvery(.15,update),controls=controls}
