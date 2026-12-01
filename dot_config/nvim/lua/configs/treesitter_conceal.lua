local M = {}

-- Neovim 0.12 computes terminal hyperlink text even in conceal-only callbacks,
-- where URLs are never used. An older query snapshot can refer to deleted lines.
-- Keep the fix in configuration, not in Homebrew's runtime files, and apply it
-- only when the exact affected implementation is present.
function M.setup()
  if vim.fn.has "nvim-0.12" == 0 or vim.fn.has "nvim-0.13" == 1 then
    return false
  end
  if vim.g.treesitter_conceal_url_fixed then
    return true
  end

  local path = vim.env.VIMRUNTIME .. "/lua/vim/treesitter/highlighter.lua"
  local source = table.concat(vim.fn.readfile(path), "\n")
  local before = [[          local url = get_url(match, buf, capture, metadata)

          if hl and not on_conceal and (not on_spell or spell ~= nil) then]]
  local after = [[          if hl and not on_conceal and (not on_spell or spell ~= nil) then
            local url = get_url(match, buf, capture, metadata)]]
  local first, last = source:find(before, 1, true)
  if not first or source:find(before, last + 1, true) then
    return false
  end

  source = source:sub(1, first - 1) .. after .. source:sub(last + 1)
  local previous = package.loaded["vim.treesitter.highlighter"]
  local patched = assert(loadstring(source, "@" .. path .. " [conceal URL fix]"))()
  if previous then
    patched.active = previous.active
  end
  package.loaded["vim.treesitter.highlighter"] = patched
  rawset(vim.treesitter, "highlighter", patched)
  vim.g.treesitter_conceal_url_fixed = true
  return true
end

return M
