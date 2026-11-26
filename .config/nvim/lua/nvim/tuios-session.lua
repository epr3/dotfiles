-- Preserve each Neovim pane independently when a TUIOS daemon restarts.
--
-- TUIOS restores pane layout and working directories but starts a fresh shell
-- in every pane. Recovery is therefore split in two: this module saves an
-- editor session keyed by the TUIOS window id and registers it, and the
-- .zshenv `_tuios_restore_nvim` guard reopens the editor only in a restored
-- pane whose registration names that exact pane.
--
-- The window id ($TUIOS_PANE_ID) is the stable identity. TUIOS resurrection
-- keeps the saved window id and allocates a new PTY, so the PTY cannot be the
-- key. The registration is fixed-order plain text (not JSON) because the shell
-- guard must not depend on jq at every shell startup.
local M = {}

local function env(name)
  local value = vim.env[name]
  if value == nil or value == '' then
    return nil
  end
  return value
end

local function pane_id()
  return env 'TUIOS_PANE_ID' or env 'TUIOS_WINDOW_ID'
end

--- Whether this Neovim runs inside a TUIOS pane, where recovery applies.
function M.enabled()
  return env 'TUIOS_ENV' == '1' and pane_id() ~= nil
end

--- Publish a fully written temp file at its final path.
--- Session files and registration contain paths and an argv, no secrets; keep
--- them private to the user anyway. A failed rename removes the orphan.
local function publish(temp, path)
  vim.fn.setfperm(temp, 'rw-------')
  if vim.fn.rename(temp, path) ~= 0 then
    vim.fn.delete(temp)
    return false
  end
  return true
end

local function write_atomic(path, lines)
  local temp = path .. '.tmp'
  if vim.fn.writefile(lines, temp) ~= 0 then
    return false
  end
  return publish(temp, path)
end

function M.setup()
  if not M.enabled() then
    return
  end
  local pane = pane_id()
  local session_name = env 'TUIOS_SESSION'
  if not pane or not session_name then
    return
  end

  local dir = vim.fn.stdpath 'state' .. '/tuios-sessions'
  if vim.fn.mkdir(dir, 'p', 448) == 0 and vim.fn.isdirectory(dir) == 0 then
    vim.notify('Cannot create TUIOS session directory: ' .. dir, vim.log.levels.ERROR)
    return
  end
  vim.fn.setfperm(dir, 'rwx------')

  local session_file = dir .. '/' .. pane .. '.vim'
  local registration_file = dir .. '/' .. pane .. '.reg'
  local enabled = false

  local function save()
    local temp = session_file .. '.tmp'
    local ok, err = pcall(vim.cmd, 'mksession! ' .. vim.fn.fnameescape(temp))
    if not ok then
      vim.notify('Cannot save TUIOS Neovim session: ' .. tostring(err), vim.log.levels.ERROR)
      return false
    end
    if not publish(temp, session_file) then
      vim.notify('Cannot publish TUIOS Neovim session: ' .. session_file, vim.log.levels.ERROR)
      return false
    end
    return true
  end

  -- Fixed field order, one value per line, read by the .zshenv guard with
  -- `read`:
  --   tuios-nvim-session 1
  --   <window id>
  --   <session name>
  --   <mksession file>
  --   <nvim executable>
  local function register()
    return write_atomic(registration_file, {
      'tuios-nvim-session 1',
      pane,
      session_name,
      session_file,
      vim.v.progpath,
    })
  end

  vim.api.nvim_create_autocmd('VimEnter', {
    once = true,
    callback = function()
      -- Defer until a session passed with -S has finished loading.
      vim.schedule(function()
        if save() and register() then
          enabled = true
        end
      end)
    end,
  })

  local timer = vim.uv.new_timer()
  timer:start(15000, 15000, vim.schedule_wrap(function()
    if enabled then
      -- Re-registering keeps a self-healing registration if it is removed
      -- while the editor keeps running.
      if save() then
        register()
      end
    end
  end))

  local quit_requested = false
  vim.api.nvim_create_autocmd('QuitPre', {
    callback = function()
      quit_requested = true
    end,
  })

  vim.api.nvim_create_autocmd('VimLeavePre', {
    callback = function()
      timer:stop()
      timer:close()
      if not enabled then
        return
      end
      if quit_requested then
        -- A normal editor exit should not resurrect an editor that was closed.
        vim.fn.delete(registration_file)
        vim.fn.delete(session_file)
      else
        -- The pane died with the daemon: keep the registration so the
        -- restored shell can reopen this session. TUIOS reports daemon
        -- shutdown as an ordinary exit, so QuitPre -- not v:dying -- is the
        -- reliable "the user closed the editor" signal.
        save()
        register()
      end
    end,
  })
end

return M
-- vim: ts=2 sts=2 sw=2 et
