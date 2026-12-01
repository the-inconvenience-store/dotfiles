local M = {}

-- macOS recursive LSP registrations may name a directory that does not exist
-- yet (for example gopls' vendor root). Keep the original LSP path filters but
-- watch the nearest existing ancestor, never outside this client's workspace.
function M.setup()
  if vim.fn.has "mac" == 0 then
    return false
  end
  local wf = require "vim.lsp._watchfiles"
  if wf._missing_root_fixed then
    return true
  end
  local original_watch = wf._watchfunc
  if original_watch ~= vim._watch.watch then
    return false
  end
  local original_register = wf.register
  local folders

  wf.register = function(reg, client_id)
    local previous = folders
    local client = vim.lsp.get_client_by_id(client_id)
    folders = client and client.workspace_folders or {}
    local ok, err = pcall(original_register, reg, client_id)
    folders = previous
    if not ok then
      error(err, 0)
    end
  end

  wf._watchfunc = function(path, opts, callback)
    local normalized = vim.fs.normalize(path)
    local boundary
    if opts and opts.uvflags and opts.uvflags.recursive then
      for _, folder in ipairs(folders or {}) do
        local root = vim.fs.normalize(vim.uri_to_fname(folder.uri))
        if normalized == root or normalized:sub(1, #root + 1) == root .. "/" then
          if not boundary or #root > #boundary then
            boundary = root
          end
        end
      end
    end
    if not boundary then
      return original_watch(path, opts, callback)
    end

    local target = normalized
    -- A fixed limit also bounds races where candidate directories disappear.
    for _ = 1, 32 do
      local stat, _, errname = vim.uv.fs_stat(target)
      if stat then
        if stat.type ~= "directory" then
          return original_watch(path, opts, callback)
        end
        local cancel = original_watch(target, opts, callback)
        local after, _, after_errname = vim.uv.fs_stat(target)
        if after or after_errname ~= "ENOENT" then
          return cancel
        end
        cancel()
      elseif errname ~= "ENOENT" then
        -- Preserve native handling of permission and other unrelated errors.
        return original_watch(path, opts, callback)
      end
      if target == boundary then
        break
      end
      local parent = vim.fs.dirname(target)
      if not parent or parent == target then
        break
      end
      target = parent
    end
    -- Do not turn a deleted workspace into a recursive home/root watch.
    return original_watch(path, opts, callback)
  end
  wf._missing_root_fixed = true
  return true
end

return M
