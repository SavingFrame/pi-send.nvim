local system = require('pi_send.system')

local M = {}

local function basename(path)
  return vim.fn.fnamemodify(path or '', ':t')
end

function M.is_pi_name(name)
  return basename(name) == 'pi'
end

local function is_pi_proc(proc)
  return M.is_pi_name(proc.cmd:match('^%S+') or '')
end

function M.tree()
  if vim.fn.executable('ps') ~= 1 then
    return { procs = {}, children = {} }
  end

  local cmd = { 'ps' }
  if (vim.env.USER or '') ~= '' then
    vim.list_extend(cmd, { '-u', vim.env.USER })
  end
  vim.list_extend(cmd, { '-ww', '-o', 'pid,ppid,args' })

  local ok, out = pcall(system.run, cmd)
  if not ok then
    return { procs = {}, children = {} }
  end

  local procs = {}
  local children = {}
  for line in vim.gsplit(out, '\n', { plain = true, trimempty = true }) do
    local pid, ppid, args = line:match('^%s*(%d+)%s+(%d+)%s+(.*)$')
    if pid and ppid and args and args ~= 'args' and args ~= 'COMMAND' then
      pid = tonumber(pid)
      ppid = tonumber(ppid)
      procs[pid] = { pid = pid, ppid = ppid, cmd = args }
      children[ppid] = children[ppid] or {}
      children[ppid][#children[ppid] + 1] = pid
    end
  end

  return { procs = procs, children = children }
end

--- Check whether the process tree rooted at `pid` contains `pi`.
function M.has_pi(pid, tree)
  local todo = { pid }
  local seen = {}
  while #todo > 0 do
    local cur = table.remove(todo, 1)
    if not seen[cur] then
      seen[cur] = true
      local proc = tree.procs[cur]
      if proc and is_pi_proc(proc) then
        return true
      end
      vim.list_extend(todo, tree.children[cur] or {})
    end
  end
  return false
end

return M
