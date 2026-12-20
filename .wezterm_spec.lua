describe('.wezterm.lua', function()
  local handlers
  local mock_wezterm
  local orig_wezterm_preload
  local orig_wezterm_loaded
  local orig_local_preload
  local orig_local_loaded

  local function load_config()
    return dofile('.wezterm.lua')
  end

  before_each(function()
    orig_wezterm_preload = package.preload['wezterm']
    orig_wezterm_loaded = package.loaded['wezterm']
    orig_local_preload = package.preload['local']
    orig_local_loaded = package.loaded['local']

    handlers = {}
    mock_wezterm = {
      config_builder = function()
        return {}
      end,
      font = function(spec)
        return {
          font = { { family = spec.family } },
          harfbuzz_features = spec.harfbuzz_features,
        }
      end,
      on = function(name, fn)
        handlers[name] = fn
      end,
      format = function(items)
        return items
      end,
      action = {
        ActivateTabRelative = function(n)
          return { 'ActivateTabRelative', n }
        end,
        EmitEvent = function(e)
          return { 'EmitEvent', e }
        end,
        CompleteSelection = function(s)
          return { 'CompleteSelection', s }
        end,
        OpenLinkAtMouseCursor = 'OpenLinkAtMouseCursor',
      },
    }

    package.loaded['wezterm'] = nil
    package.preload['wezterm'] = function()
      return mock_wezterm
    end
    package.loaded['local'] = nil
    package.preload['local'] = function()
      error('module local not found')
    end
  end)

  after_each(function()
    package.preload['wezterm'] = orig_wezterm_preload
    package.loaded['wezterm'] = orig_wezterm_loaded
    package.preload['local'] = orig_local_preload
    package.loaded['local'] = orig_local_loaded
  end)

  it('does not leak globals', function()
    local before_globals = {}
    for k in pairs(_G) do
      before_globals[k] = true
    end

    load_config()

    for k in pairs(_G) do
      assert.is_true(before_globals[k], 'Leaked global: ' .. tostring(k))
    end
  end)

  it('configures window layout and appearance', function()
    local config = load_config()

    assert.are.equal('INTEGRATED_BUTTONS|RESIZE', config.window_decorations)
    assert.are.equal(59, config.initial_rows)
    assert.are.equal(210, config.initial_cols)
    assert.is_false(config.adjust_window_size_when_changing_font_size)
  end)

  it('configures valid hex colors in the colour scheme', function()
    local config = load_config()
    local hex_pattern = '^#%x%x%x%x%x%x$'

    local scalar_fields = {
      'foreground',
      'background',
      'cursor_bg',
      'cursor_fg',
      'cursor_border',
      'selection_fg',
      'selection_bg',
      'scrollbar_thumb',
      'split',
    }
    for _, field in ipairs(scalar_fields) do
      assert.is_truthy(
        config.colors[field]:match(hex_pattern),
        'Invalid hex color for colors.' .. field .. ': ' .. tostring(config.colors[field])
      )
    end

    assert.are.equal(8, #config.colors.ansi)
    assert.are.equal(8, #config.colors.brights)
    for i = 1, 8 do
      assert.is_truthy(config.colors.ansi[i]:match(hex_pattern))
      assert.is_truthy(config.colors.brights[i]:match(hex_pattern))
    end
  end)

  it('selects an initial configured font on startup', function()
    local config = load_config()
    local valid_fonts = {
      ['Atkinson Hyperlegible Mono'] = 12,
      ['Cascadia Code'] = 12.5,
      ['Inconsolata'] = 14,
      ['Iosevka'] = 13.5,
      ['Ioskeley Mono'] = 13,
    }

    local family = config.font.font[1].family
    assert.is_not_nil(valid_fonts[family], 'Unexpected initial font: ' .. tostring(family))
    assert.are.equal(valid_fonts[family], config.font_size)
  end)

  describe('cycle-font event', function()
    local function make_mock_window(initial_family, initial_size, initial_overrides)
      local state = {
        font = { font = { { family = initial_family } } },
        font_size = initial_size,
        overrides = initial_overrides,
      }
      local window = {
        effective_config = function()
          return state
        end,
        get_config_overrides = function()
          return state.overrides
        end,
        set_config_overrides = function(_, overrides)
          state.overrides = overrides
          state.font = overrides.font
          state.font_size = overrides.font_size
        end,
      }
      return window, state
    end

    it('cycles through configured fonts in sorted order and wraps around', function()
      load_config()
      local expected_order = {
        { family = 'Atkinson Hyperlegible Mono', size = 12 },
        { family = 'Cascadia Code', size = 12.5 },
        { family = 'Inconsolata', size = 14 },
        { family = 'Iosevka', size = 13.5 },
        { family = 'Ioskeley Mono', size = 13 },
      }
      local window, state = make_mock_window('Ioskeley Mono', 13, { existing_opt = true })

      for _, expected in ipairs(expected_order) do
        handlers['cycle-font'](window)
        assert.are.equal(expected.family, state.font.font[1].family)
        assert.are.equal(expected.size, state.font_size)
        assert.is_true(state.overrides.existing_opt)
      end
    end)

    it('falls back to the first sorted font when current font is unknown', function()
      load_config()
      local window, state = make_mock_window('Unknown Font', 10, nil)

      handlers['cycle-font'](window)
      assert.are.equal('Atkinson Hyperlegible Mono', state.font.font[1].family)
      assert.are.equal(12, state.font_size)
    end)
  end)

  it('updates right status bar with current font name and size', function()
    load_config()
    local captured_status
    local mock_window = {
      effective_config = function()
        return {
          font = { font = { { family = 'Ioskeley Mono' } } },
          font_size = 13,
        }
      end,
      set_right_status = function(_, status)
        captured_status = status
      end,
    }

    handlers['update-right-status'](mock_window)
    assert.are.same({
      'ResetAttributes',
      { Background = { Color = '#666666' } },
      { Foreground = { Color = 'White' } },
      { Text = ' Ioskeley Mono 13pt  ' },
    }, captured_status)
  end)

  it('configures key bindings', function()
    local config = load_config()

    assert.are.same({
      {
        key = 'LeftArrow',
        mods = 'CMD',
        action = { 'ActivateTabRelative', -1 },
      },
      {
        key = 'RightArrow',
        mods = 'CMD',
        action = { 'ActivateTabRelative', 1 },
      },
      {
        key = 'F',
        mods = 'CMD|SHIFT',
        action = { 'EmitEvent', 'cycle-font' },
      },
    }, config.keys)
  end)

  it('configures mouse bindings and word selection boundary', function()
    local config = load_config()

    assert.are.same({
      {
        event = { Up = { streak = 1, button = 'Left' } },
        mods = 'NONE',
        action = { 'CompleteSelection', 'ClipboardAndPrimarySelection' },
      },
      {
        event = { Up = { streak = 1, button = 'Left' } },
        mods = 'CMD',
        action = 'OpenLinkAtMouseCursor',
      },
    }, config.mouse_bindings)
    assert.are.equal(' \t\n{}[]()"\'`:,=*|', config.selection_word_boundary)
  end)

  it('applies local overrides when local.lua exists', function()
    local called = false
    package.preload['local'] = function()
      return function(cfg)
        called = true
        cfg.initial_rows = 42
      end
    end

    local config = load_config()
    assert.is_true(called)
    assert.are.equal(42, config.initial_rows)
  end)
end)
