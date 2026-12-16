---@diagnostic disable: undefined-field, missing-fields
local fff = require('fff')
local rust = require('fff.rust')
local picker = require('fff.picker_ui.picker_ui')

describe('picker when the current window leaves it', function()
  local root, buffers, original_buf

  before_each(function()
    original_buf = vim.api.nvim_get_current_buf()
    vim.o.columns = 140
    vim.o.lines = 32
    root = vim.fn.tempname()
    vim.fn.mkdir(root, 'p')
    root = vim.uv.fs_realpath(root)
    buffers = {}
    for _, name in ipairs({ 'alpha_beta.lua', 'bravo_gamma.lua' }) do
      local buf = vim.fn.bufadd(root .. '/' .. name)
      vim.fn.bufload(buf)
      buffers[#buffers + 1] = buf
    end
    vim.g.fff = {
      base_path = root,
      frecency = { enabled = false },
      history = { enabled = false },
      logging = { enabled = false },
    }
    rust.cleanup_file_picker()
    require('fff.core').mark_file_picker_uninitialized()
    require('fff.core').ensure_initialized()
    require('fff.file_picker').setup()
    rust.wait_for_initial_scan(10000)
    vim.api.nvim_set_current_buf(buffers[1])
  end)

  after_each(function()
    if picker.state.active then picker.close() end
    vim.cmd('stopinsert')
    vim.wait(30, function() return false end)
    if vim.api.nvim_buf_is_valid(original_buf) then vim.api.nvim_set_current_buf(original_buf) end
    for _, buf in ipairs(buffers or {}) do
      if vim.api.nvim_buf_is_valid(buf) then vim.api.nvim_buf_delete(buf, { force = true }) end
    end
    rust.stop_background_monitor()
    rust.cleanup_file_picker()
    require('fff.core').mark_file_picker_uninitialized()
    vim.g.fff = nil
    vim.g.neorex = nil
    vim.fn.delete(root, 'rf')
  end)

  local function leave_picker()
    fff.buffers({ layout = { prompt_position = 'top' } })
    assert.is_true(picker.state.active)
    assert.are.equal(buffers[1], vim.api.nvim_win_get_buf(picker.state.opener_win))
    vim.api.nvim_set_current_win(picker.state.opener_win)
  end

  it('closes in Neovim', function()
    leave_picker()
    assert.is_true(vim.wait(1000, function() return not picker.state.active end))
  end)

  it('stays open when neorex moves the window under it', function()
    vim.g.neorex = true
    leave_picker()
    assert.is_true(vim.wait(1000, function() return vim.api.nvim_get_current_win() == picker.state.input_win end))
    assert.is_true(picker.state.active)
  end)
end)
