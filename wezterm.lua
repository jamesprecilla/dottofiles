local wezterm = require("wezterm")

local config = wezterm.config_builder()

wezterm.on("window-config-reloaded", function(window, pane)
  window:perform_action(wezterm.action.SetWindowLevel("AlwaysOnTop"), pane)
end)

-- Codex emits a BEL when it needs approval. Bring that exact pane and its
-- containing WezTerm window to the foreground, even from another app/Space.
wezterm.on("bell", function(window, pane)
  local process_name = pane:get_foreground_process_name() or ""
  if process_name:lower():find("codex", 1, true) then
    pane:activate()
    window:focus()
  end
end)

-- Color tabs by the project folder they're in (subfolders included).
-- Colors are from Catppuccin Latte; other tabs keep the default look.
local tab_colors = {
  { path = "/Users/james/Work/Projects/blor/prod", color = "#d20f39" },        -- red
  { path = "/Users/james/Work/Projects/qr-code/OG-QR_Web", color = "#40a02b" }, -- green
  { path = "/Users/james/Work/Projects/hostbill_new", color = "#1e66f5" },     -- blue
}

wezterm.on("format-tab-title", function(tab)
  local cwd = tab.active_pane.current_working_dir
  local path = cwd and (cwd.file_path or tostring(cwd)) or ""
  for _, rule in ipairs(tab_colors) do
    if path == rule.path or path:sub(1, #rule.path + 1) == rule.path .. "/" then
      return {
        { Background = { Color = tab.is_active and rule.color or "#ccd0da" } },
        { Foreground = { Color = tab.is_active and "#eff1f5" or rule.color } },
        { Text = " " .. tab.active_pane.title .. " " },
      }
    end
  end
end)

-- macOS window title without Claude Code's spinner (◐◑◒◓, ✳, braille dots):
-- it changed the title ~2x/s and made AeroSpace re-layout every window non-stop (high CPU).
wezterm.on("format-window-title", function(tab, pane, tabs)
  local title = pane.title:gsub("^[^%w%[%(~/]+%s*", "")
  local index = ""
  if #tabs > 1 then
    index = string.format("[%d/%d] ", tab.tab_index + 1, #tabs)
  end
  return index .. title
end)

config.font = wezterm.font("JetBrainsMono Nerd Font Mono")
config.font_size = 20
config.enable_tab_bar = true
config.window_decorations = "RESIZE"
config.color_scheme = "Catppuccin Latte"
-- Light tab bar to match Catppuccin Latte (the default frame is dark)
config.window_frame = {
  active_titlebar_bg = "#dce0e8",
  inactive_titlebar_bg = "#dce0e8",
}
config.colors = {
  tab_bar = {
    background = "#dce0e8",
    active_tab = { bg_color = "#eff1f5", fg_color = "#4c4f69" },
    inactive_tab = { bg_color = "#ccd0da", fg_color = "#5c5f77" },
    inactive_tab_hover = { bg_color = "#bcc0cc", fg_color = "#4c4f69" },
    new_tab = { bg_color = "#dce0e8", fg_color = "#5c5f77" },
    new_tab_hover = { bg_color = "#bcc0cc", fg_color = "#4c4f69" },
  },
}
config.enable_scroll_bar = false
config.max_fps = 255   -- the default 60 really draws ~30 fps on a 60 Hz screen (measured dragging in pdfview); 255 gives ~58
config.audible_bell = "SystemBeep"
config.enable_kitty_graphics = true   -- off by default; yazi/imgview uses the kitty image protocol
config.send_composed_key_when_left_alt_is_pressed = true   -- left Option types accents (⌥` e → è)

config.keys = {
  -- Tab movement
  { key = "e", mods = "CMD", action = wezterm.action.MoveTabRelative(-1) },
  { key = "r", mods = "CMD", action = wezterm.action.MoveTabRelative(1) },

  -- Faster Scrolling (5 lines at a time)
  { key = "s", mods = "CMD", action = wezterm.action.ScrollByLine(-5) },
  { key = "x", mods = "CMD", action = wezterm.action.ScrollByLine(5) },

  -- Scroll to Top/Bottom (CMD + SHIFT)
  { key = "s", mods = "CMD|SHIFT", action = wezterm.action.ScrollToTop },
  { key = "x", mods = "CMD|SHIFT", action = wezterm.action.ScrollToBottom },
}

-- Cmd+wheel zooms and Cmd+Option+wheel moves left/right in ./pdfview. Programs never see Cmd,
-- so send the codes of Ctrl+wheel / Option+wheel, only to panes where pdfview is running.
local function pdfview_wheel(button, mods, code)
  return {
    event = { Down = { streak = 1, button = button } },
    mods = mods,
    mouse_reporting = true,
    action = wezterm.action_callback(function(_, pane)
      if pane:get_user_vars().pdfview == "1" then
        pane:send_text(string.format("\x1b[<%d;1;1M", code))
      end
    end),
  }
end

config.mouse_bindings = {
  pdfview_wheel({ WheelUp = 1 }, "CMD", 80),
  pdfview_wheel({ WheelDown = 1 }, "CMD", 81),
  pdfview_wheel({ WheelUp = 1 }, "CMD|ALT", 72),
  pdfview_wheel({ WheelDown = 1 }, "CMD|ALT", 73),
}

config.window_padding = {
  left = 10,
  right = 10,
  top = 10,
  bottom = 0
}

return config
