local config = require('pi_send.config')
local process = require('pi_send.process')
local system = require('pi_send.system')

local M = {}

-- Runs inside `rex do`. Lists terminal blocks with their window position,
-- title, and process info. A script is attached only to its own session, so
-- other sessions must be attached before they can be viewed.
local list_script = [[
local sessions = {}
if rex.args.current_session_only and rex.session_id then
  sessions[1] = { session_id = rex.session_id }
else
  local list, err = rex.call('session.list')
  if not list then error(err, 0) end
  sessions = list.sessions or {}
end

local status = rex.call('server.status')
local out = {}
for _, s in ipairs(sessions) do
  if s.session_id ~= rex.session_id then
    rex.call('session.attach', { session_id = s.session_id })
  end
  local view = rex.call('session.view', { session_id = s.session_id })
  if view then
    for wi, w in ipairs(view.windows or {}) do
      for _, layer in ipairs(w.layers or {}) do
        for _, b in ipairs(layer.blocks or {}) do
          if b.creator_name == 'com.superlogical.terminal' then
            local function call(method)
              return rex.call('block.method', {
                session_id = s.session_id,
                block_id = b.block_id,
                method = method,
              })
            end
            local title = call('title')
            out[#out + 1] = {
              session_id = s.session_id,
              session = view.label or s.label or '',
              window_id = w.window_id,
              window_index = wi,
              window = w.label or '',
              block_id = b.block_id,
              label = b.label or '',
              host_id = b.host_id,
              title = title and title.title or '',
              process = call('process'),
            }
          end
        end
      end
    end
  end
end

return { host_id = status and status.host_id, blocks = out }
]]

local function proc_is_pi(proc)
  if type(proc) ~= 'table' then
    return false
  end
  return process.is_pi_name(proc.argv0 and proc.argv0:gsub('^%-', ''))
    or process.is_pi_name(proc.name)
    or process.is_pi_name(proc.script)
end

local function block_has_pi(block, host_id, tree)
  local info = block.process
  if type(info) ~= 'table' then
    return false
  end
  if proc_is_pi(info.foreground) or proc_is_pi(info.child) then
    return true
  end
  for _, proc in ipairs(type(info.ancestors) == 'table' and info.ancestors or {}) do
    if proc_is_pi(proc) then
      return true
    end
  end
  -- Fall back to walking the local process tree for blocks on this machine.
  local child = type(info.child) == 'table' and info.child.pid or nil
  if child and tree and (block.host_id == nil or block.host_id == host_id) then
    return process.has_pi(child, tree)
  end
  return false
end

function M.available()
  return vim.fn.executable('rex') == 1
end

function M.panes()
  local args = vim.json.encode({
    current_session_only = config.get().rex.current_session_only,
  })
  local out = system.run({ 'rex', 'do', '--args', args, '-e', list_script })
  local ok, data = pcall(vim.json.decode, out, { luanil = { object = true, array = true } })
  if not ok or type(data) ~= 'table' then
    error('Failed to parse rex output: ' .. vim.trim(out))
  end

  local panes = {}
  local tree
  for _, block in ipairs(data.blocks or {}) do
    local has_pi = block_has_pi(block, data.host_id, nil)
    if not has_pi then
      tree = tree or process.tree()
      has_pi = block_has_pi(block, data.host_id, tree)
    end
    if has_pi then
      local fg = type(block.process) == 'table' and block.process.foreground or {}
      panes[#panes + 1] = {
        backend = 'rex',
        id = block.block_id,
        session_id = block.session_id,
        session = block.session,
        window_id = block.window_id,
        window_index = tostring(block.window_index),
        window = block.window,
        title = block.title or '',
        command = type(fg) == 'table' and (fg.argv0 or fg.name) or block.label or '',
        cwd = type(fg) == 'table' and fg.cwd or '',
      }
    end
  end

  return panes
end

function M.send(pane, msg)
  local data = msg
  if config.get().send.append_newline then
    data = data .. '\n'
  end
  system.run({
    'rex',
    'block',
    'call',
    '-s',
    pane.session_id,
    '-b',
    pane.id,
    'write',
    '-',
  }, { stdin = vim.json.encode({ data = data }) })
end

return M
