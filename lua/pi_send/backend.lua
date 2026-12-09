local config = require('pi_send.config')

local M = {}

local backends = {
  tmux = function()
    return require('pi_send.tmux')
  end,
  rex = function()
    return require('pi_send.rex')
  end,
}

--- Resolve the configured backend into a list of backend names.
function M.enabled()
  local opt = config.get().backend
  if opt == 'tmux' or opt == 'rex' then
    return { opt }
  end
  if type(opt) == 'table' then
    return opt
  end

  -- auto: prefer the multiplexer Neovim is running in, then anything usable.
  local ret = {}
  if (vim.env.REX_BLOCK or '') ~= '' and vim.fn.executable('rex') == 1 then
    ret[#ret + 1] = 'rex'
  end
  if (vim.env.TMUX or '') ~= '' and vim.fn.executable('tmux') == 1 then
    ret[#ret + 1] = 'tmux'
  end
  if #ret == 0 then
    if vim.fn.executable('rex') == 1 then
      ret[#ret + 1] = 'rex'
    end
    if vim.fn.executable('tmux') == 1 then
      ret[#ret + 1] = 'tmux'
    end
  end
  return ret
end

local function get(name)
  local load = backends[name]
  if not load then
    error('Unknown pi-send backend: ' .. tostring(name))
  end
  return load()
end

--- List pi panes from every enabled backend.
--- Errors are raised only if every backend failed.
function M.panes()
  local names = M.enabled()
  if #names == 0 then
    error('No supported backend found (tmux or rex)')
  end

  local panes = {}
  local errors = {}
  for _, name in ipairs(names) do
    local ok, result = pcall(get(name).panes)
    if ok then
      vim.list_extend(panes, result)
    else
      errors[#errors + 1] = name .. ': ' .. tostring(result)
    end
  end

  if #errors == #names then
    error(table.concat(errors, '\n'))
  end
  return panes
end

function M.send(pane, msg)
  return get(pane.backend).send(pane, msg)
end

function M.describe(pane)
  return string.format('%s pane %s:%s', pane.backend, pane.session, pane.window_index)
end

return M
