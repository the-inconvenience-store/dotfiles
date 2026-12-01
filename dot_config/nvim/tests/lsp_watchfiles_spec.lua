-- Run with NVIM_WATCH_FIX=0 (red) or =1 (candidate) in a CLEAN headless Nvim.
-- Only writes inside the caller-provided scratch fixture directory.
local uv = vim.uv
local fixture = assert(vim.env.NVIM_WATCH_FIXTURE)
assert(vim.fs.basename(fixture):find('nvim-watch-enoent-', 1, true) == 1)
local missing = fixture .. '/vendor'
assert(not uv.fs_stat(missing), 'fixture vendor must initially be absent')
local fixed = vim.env.NVIM_WATCH_FIX == '1'
local messages, notifications, attempts = {}, {}, {}
local original_notify = vim.notify_once
vim.notify_once = function(msg, level)
  messages[#messages + 1] = {message=msg,level=level}
  original_notify(msg, level)
end
local client = {
  id=98001, name='isolated-gopls-registration-fixture',
  capabilities={workspace={didChangeWatchedFiles={dynamicRegistration=true}}},
  workspace_folders={{uri=vim.uri_from_fname(fixture),name=fixture}},
  notify=function(_, method, params)
    notifications[#notifications+1]={method=method,params=params}
  end,
}
vim.lsp.get_client_by_id = function(id) assert(id == client.id); return client end
local wf = require('vim.lsp._watchfiles')
assert(wf._watchfunc == vim._watch.watch, 'repro requires macOS watch backend')
if fixed then assert(require('configs.lsp_watchfiles').setup()) end
local real_watch = wf._watchfunc
wf._watchfunc = function(path, opts, cb)
  local target = path
  attempts[#attempts+1]={requested=path,watched=target,caller=debug.traceback('',2)}
  return real_watch(target, opts, cb)
end
local reg={id='missing-vendor',method='workspace/didChangeWatchedFiles',registerOptions={watchers={
  {globPattern={baseUri=vim.uri_from_fname(missing),pattern='**/*.{go,mod,sum,work}'},kind=7},
}}}
wf.register(reg, client.id)
vim.wait(200, function() return false end, 20)
assert(uv.fs_mkdir(missing, 448))
vim.wait(200, function() return false end, 20)
local expected = missing .. '/fixture.go'
vim.fn.writefile({'package fixture'},expected)
local function has_event()
  for _,n in ipairs(notifications) do
    for _,change in ipairs(n.params.changes) do
      if change.uri == vim.uri_from_fname(expected) then return true end
    end
  end
  return false
end
local recovered=vim.wait(2500,has_event,20)
if not fixed then
  assert(#messages == 1 and messages[1].message == 'watch.watch: ENOENT: no such file or directory', 'exact warning not reproduced')
end
local negative_filter_ok, cancellation_ok
if fixed then
  assert(recovered, 'candidate failed to watch newly created path')
  local before = #notifications
  vim.fn.writefile({'package outside'},fixture .. '/outside.go')
  vim.fn.writefile({'not Go'},missing .. '/ignored.txt')
  vim.wait(500,function() return false end,20)
  negative_filter_ok = #notifications == before
  assert(negative_filter_ok, 'ancestor fallback widened registration matching')
end
wf.unregister(reg,client.id)
if fixed then
  local before = #notifications
  vim.fn.writefile({'package canceled'},missing .. '/after_cancel.go')
  vim.wait(500,function() return false end,20)
  cancellation_ok = #notifications == before
  assert(cancellation_ok, 'unregister did not stop watcher')
end
local report={fixed=fixed,warning=messages,attempts=attempts,notifications=notifications,recovered=recovered,negative_filter_ok=negative_filter_ok,cancellation_ok=cancellation_ok}
print(vim.json.encode(report))
if recovered then vim.cmd('qa!') else vim.cmd('cquit 1') end
