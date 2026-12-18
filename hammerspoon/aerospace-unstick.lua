-- AeroSpace hides windows of other workspaces in the bottom-right corner of the screen.
-- Sometimes (moving WezTerm in exec-on-workspace-change) it forgets to bring a floating
-- window back when its workspace is shown. aerospace.toml calls
-- hammerspoon://aerospace-unstick?ids=<window ids of the focused workspace>; any of them
-- still parked in the corner is put back, centered on its screen.
local function unstick(ids)
  for id in (ids or ""):gmatch("%d+") do
    local w = hs.window.get(tonumber(id))
    if w and w:isStandard() and not w:isMinimized() then
      local f, s = w:frame(), (w:screen() or hs.screen.mainScreen()):fullFrame()
      if f.x >= s.x + s.w - 10 and f.y >= s.y + s.h - 50 then
        local vf = (w:screen() or hs.screen.mainScreen()):frame()
        local width, height = math.min(f.w, vf.w), math.min(f.h, vf.h)
        w:setFrame({x = vf.x + (vf.w - width) / 2, y = vf.y + (vf.h - height) / 2, w = width, h = height}, 0)
      end
    end
  end
end

hs.urlevent.bind("aerospace-unstick", function(_, params)
  local ids = params.ids
  hs.timer.doAfter(.4, function() unstick(ids) end)   -- let AeroSpace finish the switch
end)

return {unstick = unstick}
