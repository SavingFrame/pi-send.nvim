local backend = require('pi_send.backend')
local notify = require('pi_send.notify').notify

local M = {}

local function prefix(pane, multi)
  local tag = multi and (pane.backend .. ' ') or ''
  return string.format('[%s%s:%s] ', tag, pane.session, pane.window_index)
end

local function title(pane)
  return pane.title ~= '' and pane.title or pane.command
end

function M.choose(cb)
  local ok, panes = pcall(backend.panes)
  if not ok then
    notify(panes, vim.log.levels.ERROR)
    return
  end

  if #panes == 0 then
    notify('No panes with pi found', vim.log.levels.WARN)
    return
  end

  if #panes == 1 then
    cb(panes[1])
    return
  end

  local seen = {}
  for _, pane in ipairs(panes) do
    seen[pane.backend] = true
  end
  local multi = vim.tbl_count(seen) > 1

  vim.ui.select(panes, {
    prompt = 'Select pi pane:',
    format_item = function(pane)
      return prefix(pane, multi) .. title(pane)
    end,
    snacks = {
      format = function(pane)
        return {
          { prefix(pane, multi), 'Comment' },
          { title(pane), 'Normal' },
        }
      end,
    },
  }, cb)
end

return M
