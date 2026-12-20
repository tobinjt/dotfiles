-- Appearance and window layout.
local function configure_window(config)
  -- Hide the title bar to give more vertical space.
  config.window_decorations = 'INTEGRATED_BUTTONS|RESIZE'

  -- Initial window size, set to the size of my personal laptop.
  config.initial_rows = 59
  config.initial_cols = 210

  -- Change rows and columns rather than changing window size when changing font
  -- size.
  config.adjust_window_size_when_changing_font_size = false
end

-- Colour scheme.
-- Copied manually from iTerm2's Solarized theme.
local function configure_colors(config)
  config.colors = {
    -- The default text color
    foreground = '#869395',
    -- The default background color
    background = '#0d2a34',

    -- Overrides the cell background color when the current cell is occupied by the
    -- cursor and the cursor style is set to Block
    cursor_bg = '#869395',
    -- Overrides the text color when the current cell is occupied by the cursor
    cursor_fg = '#163540',
    -- Specifies the border color of the cursor when the cursor style is set to Block,
    -- or the color of the vertical or horizontal bar when the cursor style is set to
    -- Bar or Underline.
    cursor_border = '#beeafc',

    -- the foreground color of selected text
    selection_fg = '#95a0a0',
    -- the background color of selected text
    selection_bg = '#163540',

    -- The color of the scrollbar "thumb"; the portion that represents the current viewport
    scrollbar_thumb = '#222222',

    -- The color of the split lines between panes
    split = '#444444',

    ansi = {
      '#163540',
      '#ca4238',
      '#88982d',
      '#ae8a2c',
      '#4689cc',
      '#c24380',
      '#519e97',
      '#ece8d6',
    },
    brights = {
      '#0d2a34',
      '#bc5329',
      '#5c6d74',
      '#697a81',
      '#869395',
      '#6c70be',
      '#95a0a0',
      '#fbf6e4',
    },
  }
end

-- Font configuration.
local function get_fonts()
  return {
    -- keep-sorted start
    -- 52 lines in Neovim.
    ['Atkinson Hyperlegible Mono'] = { size = 12, features = { 'zero' } },
    -- 55 lines in Neovim.
    ['Cascadia Code'] = { size = 12.5, features = { 'calt', 'zero' } },
    -- 55 lines in Neovim.
    ['Inconsolata'] = { size = 14 },
    -- 48 lines in Neovim.
    ['Iosevka'] = { size = 13.5, features = { 'calt' } },
    -- 50 lines in Neovim.
    ['Ioskeley Mono'] = { size = 13, features = { 'calt' } },
    -- keep-sorted end
  }
end

local function sorted_keys(tbl)
  local keys = {}
  for k in pairs(tbl) do
    table.insert(keys, k)
  end
  table.sort(keys)
  return keys
end

local function apply_font(wezterm, target, name, font_config)
  target.font = wezterm.font({
    family = name,
    harfbuzz_features = font_config.features,
  })
  target.font_size = font_config.size
end

local function next_font_name(font_names, current_name)
  for i, name in ipairs(font_names) do
    if name == current_name then
      return font_names[(i % #font_names) + 1]
    end
  end
  return font_names[1]
end

local function cycle_font(wezterm, window, fonts, font_names)
  local current = window:effective_config().font.font[1].family
  local next_name = next_font_name(font_names, current)
  local overrides = window:get_config_overrides() or {}
  apply_font(wezterm, overrides, next_name, fonts[next_name])
  window:set_config_overrides(overrides)
end

local function configure_fonts(wezterm, config)
  local fonts = get_fonts()
  local font_names = sorted_keys(fonts)

  -- Pick a random font on startup.
  local initial_name = font_names[math.random(#font_names)]
  apply_font(wezterm, config, initial_name, fonts[initial_name])

  -- Cycle to the next font in the sorted list for the current window.
  wezterm.on('cycle-font', function(window)
    cycle_font(wezterm, window, fonts, font_names)
  end)
end

-- Status bar.
-- Add font name and size to status bar.
local function configure_status_bar(wezterm)
  wezterm.on('update-right-status', function(window)
    local effective = window:effective_config()
    local font = effective.font.font[1].family
    local size = effective.font_size
    local status = wezterm.format({
      'ResetAttributes',
      { Background = { Color = '#666666' } },
      { Foreground = { Color = 'White' } },
      { Text = string.format(' %s %spt  ', font, size) },
    })
    window:set_right_status(status)
  end)
end

-- Key bindings.
local function configure_keys(wezterm, config)
  config.keys = {
    {
      -- CMD-left-arrow moves one tab left.
      key = 'LeftArrow',
      mods = 'CMD',
      action = wezterm.action.ActivateTabRelative(-1),
    },
    {
      -- CMD-right-arrow moves one tab right.
      key = 'RightArrow',
      mods = 'CMD',
      action = wezterm.action.ActivateTabRelative(1),
    },
    {
      -- CMD-Shift-F cycles through the configured fonts.
      key = 'F',
      mods = 'CMD|SHIFT',
      action = wezterm.action.EmitEvent('cycle-font'),
    },
  }
end

-- Mouse bindings and text selection.
local function configure_mouse_and_selection(wezterm, config)
  -- Copied from https://wezfurlong.org/wezterm/config/mouse.html#configuring-mouse-assignments
  -- and cleaned up.
  config.mouse_bindings = {
    -- Change the default click behavior so that it only selects text and doesn't
    -- open hyperlinks.
    {
      event = {
        Up = {
          streak = 1,
          button = 'Left',
        },
      },
      mods = 'NONE',
      action = wezterm.action.CompleteSelection('ClipboardAndPrimarySelection'),
    },
    -- And make CMD-Click open hyperlinks.
    {
      event = {
        Up = {
          streak = 1,
          button = 'Left',
        },
      },
      mods = 'CMD',
      action = wezterm.action.OpenLinkAtMouseCursor,
    },
  }

  -- Recognise extra characters as word separators.
  -- https://wezfurlong.org/wezterm/config/lua/config/selection_word_boundary.html
  config.selection_word_boundary = ' \t\n{}[]()"\'`' .. ':,=*|'
end

-- Machine-specific local overrides.
local function apply_local_config(config)
  local config_file_found, function_to_call = pcall(require, 'local')
  if config_file_found then
    function_to_call(config)
  end
end

local function build_config()
  local wezterm = require('wezterm')
  local config = wezterm.config_builder()

  configure_window(config)
  configure_colors(config)
  configure_fonts(wezterm, config)
  configure_status_bar(wezterm)
  configure_keys(wezterm, config)
  configure_mouse_and_selection(wezterm, config)
  apply_local_config(config)

  return config
end

return build_config()
