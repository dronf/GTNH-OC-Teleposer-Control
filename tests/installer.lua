-- Simulate directory moves, interrupted downloads, launcher collisions and rollback.
return function(check)
  local open,loadFile,output=io.open,loadfile,print
  local install=assert(loadFile("install.lua"))
  local launcher=assert(loadFile("bin/teleposer.lua"))
  local update=assert(loadFile("bin/teleposer-update.lua"))
  local function source(path)
    local file=assert(open(path,"rb"))
    local s=file:read("*a")
    file:close()
    return (s:gsub("\r\n","\n"))
  end
  local app="/home/teleposer-control"
  local stage="/home/.teleposer-install"
  local disk,mode,requests,fault
  local function reset()
    requests,fault,mode=0,false,""
    disk={["/home"]=true,["/home/main.lua"]="foreign",["/home/config.lua"]="return {unrelated=true}",
      ["/home/LICENSE"]="user license",["/home/.shrc"]="echo hello\n"}
  end
  local function path(p) return (p:gsub("/$","")) end
  local function under(p,dir) return p==dir or p:sub(1,#dir+1)==dir.."/" end
  local fs={}
  function fs.path(p)return p:match("^(.*/)") end
  function fs.exists(p)return disk[path(p)]~=nil end
  function fs.isDirectory(p)return disk[path(p)]==true end
  function fs.size(p)return #(disk[p] or "") end
  function fs.makeDirectory(p)disk[path(p)]=true;return true end
  function fs.remove(p)
    for file in pairs(disk) do if under(file,p) then disk[file]=nil end end
    return true
  end
  function fs.rename(a,b)
    if (mode=="commit" or mode=="rollback") and b=="/home/bin/teleposer-update.lua" and not fault then
      fault=true;return nil,"disk error"
    end
    if mode=="rollback" and a==stage.."/previous" then return nil,"restore error" end
    if not disk[a] or disk[b] then return nil,"bad rename "..a.." to "..b end
    local changes={}
    for file,data in pairs(disk) do
      if under(file,a) then changes[b..file:sub(#a+1)]=data end
    end
    fs.remove(a)
    for file,data in pairs(changes) do disk[file]=data end
    return true
  end
  local function wget(flag,url,dest)
    assert(flag=="-f")
    local prefix="https://raw.githubusercontent.com/dronf/GTNH-OC-Teleposer-Control/"
    assert(url:sub(1,#prefix)==prefix)
    local ref,name=url:sub(#prefix+1):match("^([^/]+)/(.+)$")
    assert(#ref==40 or (ref=="main" and name=="install.lua"))
    requests=requests+1
    if mode=="network" and name=="src/teleposer.lua" then return nil,"offline" end
    disk[dest]=source(name)
    if mode=="partial" and name=="src/touch-ui.lua" then disk[dest]="local ui={}" end
    if mode=="empty" then disk[dest]="" end
    if mode=="corrupt" then disk[dest]="X"..disk[dest]:sub(2) end
    return true
  end
  package.loaded.filesystem=fs
  local tmp,stderr=os.tmpname,io.stderr
  os.tmpname=function()return "/tmp/test-installer" end
  io.stderr={write=function() end}
  print=function()end
  io.open=function(p,access)
    if p:sub(1,1)~="/" then
      local data=source(p)
      return {read=function()return data end,close=function()end}
    end
    if access:sub(1,1)=="w" then disk[p]="" end
    if type(disk[p])~="string" then return nil,"missing "..p end
    return {read=function()return disk[p]end,close=function()end,
      write=function(_,data)disk[p]=data;return true end}
  end
  loadfile=function(p)
    if p=="/bin/wget.lua" then return wget end
    return load(assert(disk[p]),"="..p)
  end
  reset()
  assert(install())
  check(requests==14 and disk[app.."/src/touch-ui.lua"]==source("src/touch-ui.lua")
    and disk[app.."/src/nbt.lua"]==source("src/nbt.lua")
    and disk[app.."/lib/inflate.lua"]==source("lib/inflate.lua"),"Incomplete install")
  check(disk["/home/main.lua"]=="foreign" and disk["/home/LICENSE"]=="user license"
    and disk["/home/config.lua"]=="return {unrelated=true}","Foreign files changed")
  launcher("--autostart");launcher("--autostart")
  check(disk["/home/.shrc"]=="echo hello\n/home/bin/teleposer.lua\n","Startup duplicated")
  launcher("--no-autostart")
  check(disk["/home/.shrc"]=="echo hello\n","Other startup commands changed")
  local custom=source("config.lua"):gsub("sides.north","sides.down")
  check(custom~=source("config.lua"),"Expected north default for fresh installs")
  disk[app.."/config.lua"]=custom
  disk[app.."/main.lua"]="previous"
  update()
  check(disk[app.."/config.lua"]==custom and disk[stage.."/previous/main.lua"]=="previous","Upgrade backup")
  check(disk[app.."/main.lua"]==source("main.lua") and not disk["/tmp/test-installer"],"Update command")
  for _,kind in ipairs({"network","partial","empty","corrupt","commit","rollback"}) do
    reset();assert(install())
    disk[app.."/main.lua"]="previous"
    mode=kind
    check(not pcall(install),"Unexpected success "..kind)
    check(disk["/home/main.lua"]=="foreign","Foreign file overwritten")
    if kind=="rollback" then check(fault and disk[stage.."/previous/main.lua"]=="previous","Missing backup")
    else check(disk[app.."/main.lua"]=="previous" and not disk[stage],"Rollback "..kind) end
  end
  reset()
  check(not pcall(install,"--migrate"),"Unrelated config accepted")
  disk["/home/config.lua"]=custom
  assert(install("--migrate"))
  check(disk[app.."/config.lua"]==custom and disk["/home/config.lua"]==custom,"Migration")
  disk[app.."/pending.dat"]="pending"
  check(not pcall(install),"Updated during pending recovery")
  reset();disk[app]=true
  check(not pcall(install),"Unmanaged installation overwritten")
  reset();disk["/home/bin/teleposer.lua"]="foreign"
  check(not pcall(install),"Launcher collision")
  reset();assert(install("--offline"))
  check(requests==0 and disk[app.."/version.lua"]==source("version.lua"),"Offline installation")
  disk[app.."/config.lua"]="broken lua"
  check(not pcall(install),"Malformed config accepted")
  io.open,loadfile,print,os.tmpname,io.stderr=open,loadFile,output,tmp,stderr
end
