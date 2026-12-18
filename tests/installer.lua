-- Installer tests use an in-memory OpenOS filesystem and downloader.
local checks = 0
local function check(ok, why) assert(ok, why); checks = checks + 1 end
local realLoadfile, realPrint = loadfile, print
local installer = assert(realLoadfile('install.lua'))
local runtimeFiles = {
 'main.lua','config.lua','version.lua','src/teleposer.lua','src/touch-ui.lua',
 'lib/program-lib.lua','lib/console-lib.lua','lib/logger-lib.lua',
 'lib/logger-handler/file-logger-handler-lib.lua',
 'lib/logger-handler/discord-logger-handler-lib.lua','LICENSE'
}
local contents = {}
for _,name in ipairs(runtimeFiles) do
 local f=assert(io.open(name,'r'));contents[name]=f:read('*a');f:close()
end
local disk, dirs, mode, requests, messages, renamed, failRestore
local stage = '/home/.teleposer-install-10000'
local function reset(kind)
 disk,dirs,requests,messages,renamed = {},{['/home/']=true},0,{},false
 mode=kind;failRestore=false
end
local fs = {}
function fs.path(path) return path:match('^(.*)/[^/]*$') .. '/' end
function fs.exists(path) return disk[path]~=nil or dirs[path]==true end
function fs.isDirectory(path) return dirs[path]==true end
function fs.makeDirectory(path) dirs[path]=true; dirs[path..'/']=true; return true end
function fs.size(path) return #(disk[path] or '') end
function fs.rename(from,to)
 if mode=='rename' and to=='/home/src/touch-ui.lua' and not renamed then
  renamed=true;return nil,'injected install failure'
 end
 if mode=='rollback' then
  if to=='/home/src/touch-ui.lua' and not renamed then
   renamed=true;return nil,'injected install failure'
  end
  if from:find('/backup/',1,true) then failRestore=true;return nil,'injected restore failure' end
 end
 if not disk[from] or disk[to] then return nil,'rename source missing or target exists' end
 disk[to]=disk[from];disk[from]=nil;return true
end
function fs.remove(path)
 disk[path]=nil;dirs[path]=nil
 for p in pairs(disk) do if p:sub(1,#path+1)==path..'/' then disk[p]=nil end end
 return true
end
local function wget(flag,url,path)
 assert(flag=='-f')
 local base='https://raw.githubusercontent.com/dronf/GTNH-OC-Teleposer-Control/main/'
 assert(url:sub(1,#base)==base,'Installer downloaded upstream code')
 local name=url:sub(#base+1)
 assert(contents[name],'Unknown runtime file: '..name)
 requests=requests+1
 if mode=='network' and requests==4 then return nil,'network unavailable' end
 disk[path]=contents[name]
 if mode=='syntax' and name=='src/touch-ui.lua' then disk[path]='<html>404</html>' end
 if mode=='empty' and name=='main.lua' then disk[path]='' end
 return true
end
package.loaded.filesystem=fs
package.loaded.computer={uptime=function() return 10 end}
_G.loadfile=function(path)
 if path=='/bin/wget.lua' then return wget end
 if disk[path] then return load(disk[path], '@'..path) end
 return nil,'file not found'
end
_G.print=function(...) messages[#messages+1]=table.concat({...},' ') end
local function run(kind,existing)
 reset(kind)
 if existing then
  for _,name in ipairs(runtimeFiles) do disk['/home/'..name]='old '..name end
 end
 local ok,err=pcall(installer)
 return ok,err
end
local ok,err=run('fresh',false)
check(ok,'Fresh install failed: '..tostring(err))
check(requests==#runtimeFiles,'Missing runtime download')
for _,name in ipairs(runtimeFiles) do check(disk['/home/'..name]==contents[name],'Incorrect installed file: '..name) end
check(not fs.exists(stage),'Staging directory not cleaned')
ok,err=run('update',true)
check(ok,'Update failed: '..tostring(err))
check(disk['/home/config.lua']=='old config.lua','Existing config overwritten')
check(disk['/home/src/touch-ui.lua']==contents['src/touch-ui.lua'],'Touch UI not updated')
for _,kind in ipairs({'network','syntax','empty','rename'}) do
 ok,err=run(kind,true)
 check(not ok,kind..' should fail')
 for _,name in ipairs(runtimeFiles) do check(disk['/home/'..name]=='old '..name,kind..' changed existing file: '..name) end
 check(not fs.exists(stage),kind..' left staging directory')
end
ok,err=run('rename',false)
check(not ok,'Fresh failed commit should report failure')
check(disk['/home/main.lua']==nil,'Fresh failed commit left partial install')
local originalStderr=io.stderr
io.stderr={write=function() end}
ok,err=run('rollback',true)
io.stderr=originalStderr
check(not ok and failRestore,'Rollback failure was not exercised')
check(fs.exists(stage) and disk[stage..'/backup/main.lua']=='old main.lua','Rollback failure deleted recoverable backup')
_G.loadfile, _G.print = realLoadfile, realPrint
print(checks .. ' installer assertions passed')
