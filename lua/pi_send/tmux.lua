local config = require('pi_send.config')
local process = require('pi_send.process')
local system = require('pi_send.system')

local M = {}

local tmux_format = table.concat({
  '#{session_id}',
  '#{pane_id}',
  '#{pane_pid}',
  '#{session_name}',
  '#{window_index}',
  '#{window_name}',
  '#{pane_index}',
  '#{pane_title}',
  '#{pane_current_command}',
  '#{pane_current_path}',
}, '\t')

function M.panes()
  local scope = config.get().tmux.current_session_only and '-s' or '-a'
  local out = system.run({ 'tmux', 'list-panes', scope, '-F', tmux_format })
  local panes = {}
  local tree = process.tree()

  for line in vim.gsplit(out, '\n', { plain = true, trimempty = true }) do
    local parts = vim.split(line, '\t', { plain = true })
    local pid = tonumber(parts[3] or '')
    local pane = {
      backend = 'tmux',
      session_id = parts[1],
      id = parts[2],
      pid = pid,
      session = parts[4],
      window_index = parts[5],
      window = parts[6],
      pane_index = parts[7],
      title = parts[8] or '',
      command = parts[9] or '',
      cwd = parts[10] or '',
    }
    if pane.pid and process.has_pi(pane.pid, tree) then
      panes[#panes + 1] = pane
    end
  end

  return panes
end

function M.send(pane, msg)
  local buffer = 'pi-send-' .. pane.id
  local stdin = msg
  if config.get().send.append_newline then
    stdin = stdin .. '\n'
  end
  system.run({ 'tmux', 'load-buffer', '-b', buffer, '-' }, { stdin = stdin })
  system.run({ 'tmux', 'paste-buffer', '-b', buffer, '-d', '-r', '-t', pane.id })
end

return M
