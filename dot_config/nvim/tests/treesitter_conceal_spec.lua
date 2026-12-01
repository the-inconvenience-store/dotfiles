-- Run with normal configuration: nvim --headless "+luafile /path/to/this-test.lua"
local api = vim.api
local b = api.nvim_create_buf(false, true)
api.nvim_set_current_buf(b)
api.nvim_buf_set_lines(b, 0, -1, false, {'[label](', 'https://example.invalid', ')'})
vim.treesitter.start(b, 'markdown_inline')
local highlighter = vim.treesitter.highlighter
local h = highlighter.active[b]
h.tree:parse()
-- Freeze an immutable query snapshot, then shorten the live buffer. This models
-- the stale snapshot seen by the conceal callback during a concurrent redraw.
local old_tree = vim.treesitter.get_string_parser('[label](\nhttps://example.invalid\n)', 'markdown_inline'):parse()[1]
api.nvim_buf_set_lines(b, 0, -1, false, {'x'})
h._conceal_line = true
h._conceal_checked = {}
h.prepare_highlight_states = function(self)
  self._highlight_states = {{tstree=old_tree, next_row=0, next_col=0, highlighter_query=self:get_query('markdown_inline')}}
end
local calls = 0
local original_get_text = vim.treesitter.get_node_text
vim.treesitter.get_node_text = function(...) calls = calls + 1; return original_get_text(...) end
local ok, err = pcall(highlighter._on_conceal_line, nil, nil, b, 0)
print('text reads', calls)
vim.treesitter.get_node_text = original_get_text
if not ok then io.stderr:write(tostring(err) .. '\n'); vim.cmd('cquit 1') end
assert(calls == 0, 'Conceal-only rendering must not extract unused URL text')
local fresh = api.nvim_create_buf(false, true)
api.nvim_buf_set_lines(fresh, 0, -1, false, {'[label](https://example.invalid)'})
vim.treesitter.start(fresh, 'markdown_inline')
local normal = highlighter.active[fresh]
normal.tree:parse()
normal:prepare_highlight_states(0, 1)
local urls = {}
local set_extmark = api.nvim_buf_set_extmark
api.nvim_buf_set_extmark = function(_, _, _, _, opts)
  if opts.url then table.insert(urls, opts.url) end
  return 1
end
highlighter._on_range(nil, nil, fresh, 0, 0, 1, 0)
api.nvim_buf_set_extmark = set_extmark
assert(vim.tbl_contains(urls, 'https://example.invalid'), 'Normal terminal hyperlinks must remain functional')
print('PASS: stale conceal snapshot is safe, no unused URL reads, normal terminal hyperlinks preserved')
vim.cmd('qa!')
