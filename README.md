# pi-send.nvim

![pi-send.nvim demo](assets/demo.gif)

Send Neovim context to a [`pi`](https://github.com/earendil-works/pi-coding-agent) coding agent running in a tmux or [Rex](https://www.superlogical.com/rex) pane.

`pi-send.nvim` turns file locations, cursor positions, and visual selections into short prompts, then pastes them into the matching `pi` pane through tmux buffers or the Rex terminal API. It is meant for a local workflow where Neovim and `pi` share the same tmux or Rex server.

Inspired by [`sidekick.nvim`](https://github.com/folke/sidekick.nvim).

## Recommended pi extension

There is also [`auto-title`](extensions/auto-title.ts), a small `pi` extension that I use together with this plugin. After the first user message it sets the terminal title to something like `pi|<title>`.

This makes choosing sessions much better. Instead of looking at a list of random panes, I can see what each `pi` session is about and send context to the correct one.

Install it by copying `extensions/auto-title.ts` to `~/.pi/agent/extensions/auto-title.ts`, then restart `pi` or run `/reload`.

## Requirements

- Neovim 0.10 or newer
- tmux or Rex (the `rex` CLI on `PATH`)
- `pi` running in a tmux pane or Rex terminal
- `ps`, used to detect whether a pane process tree contains `pi`

## Installation

### vim.pack, Neovim 0.12+

```lua
vim.pack.add({
  'https://github.com/SavingFrame/pi-send.nvim',
})

require('pi_send').setup()

vim.keymap.set({ 'n', 'x' }, '<leader>aa', function()
  require('pi_send').send({ msg = '{this}' })
end, { desc = 'Send context to pi' })

vim.keymap.set('n', '<leader>af', function()
  require('pi_send').send({ msg = '{file}' })
end, { desc = 'Send file to pi' })

vim.keymap.set('n', '<leader>al', function()
  require('pi_send').send({ msg = '{line}' })
end, { desc = 'Send line to pi' })

vim.keymap.set('n', '<leader>ap', function()
  require('pi_send').send({ msg = '{position}' })
end, { desc = 'Send cursor position to pi' })

vim.keymap.set('x', '<leader>as', function()
  require('pi_send').send({ msg = '{selection}' })
end, { desc = 'Send selection to pi' })
```

### lazy.nvim

```lua
{
  'SavingFrame/pi-send.nvim',
  main = 'pi_send',
  opts = {},
  keys = {
    {
      '<leader>aa',
      function()
        require('pi_send').send({ msg = '{this}' })
      end,
      mode = { 'n', 'x' },
      desc = 'Send context to pi',
    },
    {
      '<leader>af',
      function()
        require('pi_send').send({ msg = '{file}' })
      end,
      desc = 'Send file to pi',
    },
    {
      '<leader>al',
      function()
        require('pi_send').send({ msg = '{line}' })
      end,
      desc = 'Send line to pi',
    },
    {
      '<leader>ap',
      function()
        require('pi_send').send({ msg = '{position}' })
      end,
      desc = 'Send cursor position to pi',
    },
    {
      '<leader>as',
      function()
        require('pi_send').send({ msg = '{selection}' })
      end,
      mode = 'x',
      desc = 'Send selection to pi',
    },
  },
}
```

The plugin does not create default keymaps. Use the mappings above or add the ones that fit your workflow.

## Setup

`setup()` is optional. These are the defaults:

```lua
require('pi_send').setup({
  -- Which multiplexer to search for pi panes.
  -- 'auto' uses Rex when $REX_BLOCK is set and tmux when $TMUX is set
  -- (both if both are set). Outside of either, it uses whichever CLI is installed.
  -- Can also be 'tmux', 'rex', or a list such as { 'rex', 'tmux' }.
  backend = 'auto',
  tmux = {
    -- Only search panes in the current tmux session.
    -- Set to false to search all sessions.
    current_session_only = true,
  },
  rex = {
    -- Only search terminals in the current Rex session.
    -- Set to false to search all sessions.
    current_session_only = true,
  },
  send = {
    -- Save the current file before sending. Abort if saving fails.
    save_before_send = true,
    -- Append a newline after the rendered message before sending it.
    append_newline = true,
  },
  templates = {
    -- Customize how placeholders render.
    file = '{location_file}',
    line = '{location_line}',
    position = '{location_position}',
    selection = '{selection}',
  },
})
```

Before sending, modified named file buffers are saved, including new files. Unnamed and non-file buffers are skipped. Set `send.save_before_send = false` to disable saving. Write autocommands run normally, and context is rendered after saving.

## Rex

With Rex, panes are found through `rex do`, which lists terminal blocks and their processes. A block counts as a `pi` pane when its foreground process, shell, or local process tree contains `pi`. Text is sent with the terminal block's `write` method. When more than one backend returns panes, the picker prefixes each entry with `tmux` or `rex`.

## Placeholders

`send()` renders placeholders in `msg` before sending.

| Placeholder | Meaning |
| --- | --- |
| `{this}` | Smart context. In a file buffer it renders as `{position}`. In a non-file visual selection it sends `this` followed by the selected text. |
| `{file}` | Relative file path when the current buffer is a readable file. |
| `{line}` | Current line location using the configured `line` template. |
| `{position}` | Current line and column location using the configured `position` template. Visual ranges are included by default. |
| `{selection}` | Current visual selection text. |
| `{location_file}` | Built in file location, formatted as `@path/to/file`. |
| `{location_line}` | Built in line location, formatted as `@path/to/file:L3`. |
| `{location_position}` | Built in position location, formatted as `@path/to/file:L3:C1`. |

Template values may also be functions:

```lua
require('pi_send').setup({
  templates = {
    position = function(data)
      return string.format('@%s:L%s:C%s', data.file, data.line, data.column)
    end,
  },
})
```

Function templates receive `(data, ctx)`. Return `nil` to make the placeholder fail to render.
