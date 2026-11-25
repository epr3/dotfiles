-- Prototype for ticket 02: per-pane Neovim session recovery in TUIOS.
-- Adapts .config/nvim/lua/nvim/zellij-session.lua from ZELLIJ_PANE_ID to a
-- stable TUIOS pane identity. NOT production wiring (ticket 04 does that).
--
-- Identity: $TUIOS_PANE_ID equals $TUIOS_WINDOW_ID (the TUIOS window UUID).
-- TUIOS restores the saved window id on daemon resurrection and allocates a
-- new PTY id, so the window id - not the PTY - is the stable per-pane key.
local M = {}

local function getenv(name)
  local value = vim.env[name]
  if value == nil or value == '' then
    return nil
  end
  return value
end

local function log(line)
  local path = getenv 'TUIOS_PROTO_LOG'
  if not path then
    return
  end
  vim.fn.writefile({ ('%.3f %s'):format(vim.uv.hrtime() / 1e9, line) }, path, 'a')
end

local function write_atomic(path, lines)
  local temp = path .. '.tmp'
  if vim.fn.writefile(lines, temp) ~= 0 then
    return false
  end
  if vim.fn.rename(temp, path) ~= 0 then
    vim.fn.delete(temp)
    return false
  end
  return true
end

function M.setup(opts)
  opts = opts or {}
  if getenv 'TUIOS_ENV' ~= '1' then
    return
  end
  local pane = getenv 'TUIOS_PANE_ID' or getenv 'TUIOS_WINDOW_ID'
  local session_name = getenv 'TUIOS_SESSION'
  if not pane or not session_name then
    return
  end

  local dir = getenv 'TUIOS_PROTO_STATE_DIR' or (vim.fn.stdpath 'state' .. '/tuios-sessions')
  if vim.fn.mkdir(dir, 'p', 448) == 0 and vim.fn.isdirectory(dir) == 0 then
    vim.notify('Cannot create TUIOS session directory: ' .. dir, vim.log.levels.ERROR)
    return
  end

  local session_file = dir .. '/' .. pane .. '.vim'
  local registration_file = dir .. '/' .. pane .. '.json'
  local enabled = false

  local function save()
    log('save-start pane=' .. pane)
    local temp = session_file .. '.tmp'
    local ok, err = pcall(vim.cmd, 'mksession! ' .. vim.fn.fnameescape(temp))
    if not ok then
      vim.notify('Cannot save TUIOS Neovim session: ' .. tostring(err), vim.log.levels.ERROR)
      return false
    end
    local renamed = vim.fn.rename(temp, session_file)
    log('save-end pane=' .. pane .. ' rename=' .. tostring(renamed))
    if renamed ~= 0 then
      vim.fn.delete(temp)
      vim.notify('Cannot publish TUIOS Neovim session: ' .. session_file, vim.log.levels.ERROR)
      return false
    end
    return true
  end

  local function register()
    log('register-start pane=' .. pane)
    local argv = { vim.v.progpath }
    -- Prototype-only: the experiment uses an isolated init file. Production
    -- recovery relies on the user's normal init and needs no extra flag.
    local init = opts.init_path or getenv 'TUIOS_PROTO_NVIM_INIT'
    if init then
      vim.list_extend(argv, { '-u', init })
    end
    vim.list_extend(argv, { '-S', session_file })
    local payload = {
      version = 1,
      pane = pane,
      session = session_name,
      cwd = vim.fn.getcwd(),
      session_file = session_file,
      argv = argv,
      updated = vim.fn.localtime(),
    }
    if not write_atomic(registration_file, { vim.json.encode(payload) }) then
      log('register-failed pane=' .. pane)
      vim.notify('Cannot register TUIOS Neovim recovery: ' .. registration_file, vim.log.levels.ERROR)
      return false
    end
    log('register-end pane=' .. pane)
    return true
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
      save()
      register()
    end
  end))

  local quit_requested = false
  vim.api.nvim_create_autocmd('QuitPre', {
    callback = function()
      quit_requested = true
      log('nvim-quit-pre pane=' .. pane)
    end,
  })

  vim.api.nvim_create_autocmd('VimLeavePre', {
    callback = function()
      timer:stop()
      timer:close()
      log(('nvim-leave pane=%s dying=%d exiting=%d quit=%s enabled=%s'):format(
        pane, vim.v.dying, vim.v.exiting, tostring(quit_requested), tostring(enabled)))
      if not enabled then
        return
      end
      if quit_requested then
        -- A normal editor exit should not resurrect an editor that was closed.
        log('delete-registration pane=' .. pane)
        vim.fn.delete(registration_file)
        vim.fn.delete(session_file)
      else
        -- The pane died with the daemon (no user quit command): keep the
        -- registration so the restored shell can reopen this session.
        -- TUIOS does not report v:dying for daemon shutdown, so QuitPre - not
        -- v:dying - is the reliable "user closed the editor" signal.
        save()
        register()
      end
    end,
  })
end

return M
