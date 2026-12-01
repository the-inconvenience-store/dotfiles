-- Run with --clean and add the configuration directory to 'runtimepath'.
local wf = require('vim.lsp._watchfiles')
local uv = vim.uv
local real_stat = uv.fs_stat
local backend = vim._watch.watch
local root = '/watch-fixture/project'
local states, attempts, cancellations, disappear
local client = {
  id=98002,
  capabilities={workspace={didChangeWatchedFiles={dynamicRegistration=true}}},
  workspace_folders={{uri=vim.uri_from_fname(root), name=root}},
}
vim.lsp.get_client_by_id = function() return client end
uv.fs_stat = function(path)
  local value = states[path]
  if value == 'directory' then return {type='directory'} end
  if value == 'file' then return {type='file'} end
  if value == 'EACCES' then return nil, 'EACCES: denied', 'EACCES' end
  return nil, 'ENOENT: missing', 'ENOENT'
end
vim._watch.watch = function(path)
  table.insert(attempts, path)
  if disappear == path then states[path] = nil end
  return function() cancellations = cancellations + 1 end
end
wf._watchfunc = vim._watch.watch
assert(require('configs.lsp_watchfiles').setup())
local function check(name, requested, map, expected, race)
  states, attempts, cancellations, disappear = map, {}, 0, race
  local reg = {id=name,registerOptions={watchers={{globPattern={baseUri=vim.uri_from_fname(requested),pattern='**/*.go'}}}}}
  wf.register(reg, client.id)
  assert(vim.deep_equal(attempts, expected), name .. ': ' .. vim.inspect(attempts))
  wf.unregister(reg, client.id)
end
check('nearest-existing-directory', root..'/vendor/nested', {[root]='directory'}, {root})
check('workspace-boundary', root..'/vendor', {}, {root..'/vendor'})
check('sibling-prefix-not-workspace', root..'-sibling/vendor', {[root]='directory'}, {root..'-sibling/vendor'})
check('permission-errors-not-reclassified', root..'/vendor', {[root]='directory',[root..'/vendor']='EACCES'}, {root..'/vendor'})
check('regular-file-not-ancestor', root..'/vendor/nested', {[root]='directory',[root..'/vendor']='file'}, {root..'/vendor/nested'})
check('disappeared-before-start', root..'/vendor', {[root]='directory',[root..'/vendor']='directory'}, {root..'/vendor', root}, root..'/vendor')
assert(cancellations == 2, 'Raced and final watchers must both be cancelled')
uv.fs_stat = real_stat
vim._watch.watch = backend
print('PASS: nearest directory, workspace boundary, sibling exclusion, permission errors, non-directory roots, bounded startup race and cancellation')
vim.cmd('qa!')
