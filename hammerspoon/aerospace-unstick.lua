-- AeroSpace hides windows of other workspaces in the bottom-right corner of the screen.
-- Sometimes (moving WezTerm during a workspace switch) it forgets to bring a floating
-- window back when its workspace is shown. aerospace.toml calls
-- hammerspoon://aerospace-unstick; any window of the focused workspace still parked in the
-- corner is put back, centered on its screen.
local function unstick(ids)
  for id in (ids or ""):gmatch("%d+") do
    local w = hs.window.get(tonumber(id))
    if w and w:isStandard() and not w:isMinimized() then
      local f, s = w:frame(), (w:screen() or hs.screen.mainScreen()):fullFrame()
      -- Up to 40 px stay visible on the MacBook's own screen.
      if f.x >= s.x + s.w - 50 and f.y >= s.y + s.h - 80 then
        local vf = (w:screen() or hs.screen.mainScreen()):frame()
        local width, height = math.min(f.w, vf.w), math.min(f.h, vf.h)
        w:setFrame({x = vf.x + (vf.w - width) / 2, y = vf.y + (vf.h - height) / 2, w = width, h = height}, 0)
      end
    end
  end
end

-- Let AeroSpace finish the switch, then only touch windows of the workspace focused *now*:
-- after a quick switch the ids sent may belong to a workspace already left again, and putting
-- those back on screen made them flash.
-- In the background: with a frozen app on screen the query takes seconds.
local M = {unstick = unstick}
hs.urlevent.bind("aerospace-unstick", function()
  M.timer = hs.timer.doAfter(.4, function()
    M.task = hs.task.new("/opt/homebrew/bin/aerospace", function(_, out) unstick(out) end,
      {"list-windows", "--workspace", "focused", "--format", "%{window-id}"})
    M.task:start()
  end)
end)

return M
