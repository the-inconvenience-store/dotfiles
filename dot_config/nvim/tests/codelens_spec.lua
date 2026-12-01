-- Run with normal configuration: nvim --headless "+luafile /path/to/this-test.lua"
vim.schedule(function()
  local ok, err = xpcall(function()
    require('lazy').load({plugins={'nvim-lspconfig'}})
    if vim.env.NVIM_CONFIG_UNDER_TEST then
      package.loaded['configs.profile'] = dofile(vim.env.NVIM_CONFIG_UNDER_TEST .. '/lua/configs/profile.lua')
      dofile(vim.env.NVIM_CONFIG_UNDER_TEST .. '/lua/configs/lspconfig.lua')
    else
      require('configs.lspconfig')
    end
    local b = vim.api.nvim_create_buf(false, true)
    local other = vim.api.nvim_get_current_buf()
    local warnings = {}
    local deprecate = vim.deprecate
    vim.deprecate = function(name, ...) table.insert(warnings, name); return deprecate(name, ...) end
    local nv = require('nvchad.configs.lspconfig')
    local attach = nv.on_attach
    nv.on_attach = function() end -- isolate NvChad mappings from the user callback under test
    vim.lsp.config.gopls.on_attach({}, b)
    nv.on_attach = attach
    vim.deprecate = deprecate
    assert(#warnings == 0, 'Deprecated call in gopls attach: ' .. table.concat(warnings, ', '))
    assert(vim.lsp.codelens.is_enabled({bufnr=b}), 'CodeLens must enable on attached buffer')
    assert(not vim.lsp.codelens.is_enabled({bufnr=other}), 'CodeLens must not enable unrelated current buffer')
    local fallback_buf = vim.api.nvim_create_buf(false, true)
    local enable, refresh = vim.lsp.codelens.enable, vim.lsp.codelens.refresh
    local fallback_opts
    vim.lsp.codelens.enable = nil
    vim.lsp.codelens.refresh = function(opts) fallback_opts = opts end
    nv.on_attach = function() end
    vim.lsp.config.gopls.on_attach({}, fallback_buf)
    nv.on_attach = attach
    vim.lsp.codelens.enable, vim.lsp.codelens.refresh = enable, refresh
    assert(fallback_opts and fallback_opts.bufnr == fallback_buf, 'Older Neovim fallback must preserve buffer scope')
    print('PASS: gopls attach has no deprecation, CodeLens enabled only for attached buffer, older API fallback preserves scope (' .. (vim.env.NVIM_CONFIG_UNDER_TEST or 'live') .. ')')
  end, debug.traceback)
  if ok then vim.cmd('qa!') else io.stderr:write(err .. '\n'); vim.cmd('cquit 1') end
end)
