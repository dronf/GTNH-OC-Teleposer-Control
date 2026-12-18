-- dronf Teleposer Control launcher
local shell = require("shell")
local fs = require("filesystem")
local home = "/home/teleposer-control"
local option = ...
if option=="--autostart" or option=="--no-autostart" then
  local path="/home/.shrc"
  local command="/home/bin/teleposer.lua"
  local original=""
  if fs.exists(path) then
    local f=assert(io.open(path,"r"))
    original=f:read("*a") or ""
    f:close()
  end
  local lines={}
  for line in original:gmatch("[^\n]*\n?") do
    if line:gsub("[\r\n]+$","")~=command then lines[#lines+1]=line end
  end
  local updated=table.concat(lines)
  if option=="--autostart" then
    if #updated>0 and updated:sub(-1)~="\n" then updated=updated.."\n" end
    updated=updated..command.."\n"
  end
  if updated~=original then
    local temp=path..".teleposer-new"
    assert(not fs.exists(temp),"Inspect "..temp.." before retrying")
    local file=assert(io.open(temp,"w"))
    assert(file:write(updated))
    file:close()
    assert(fs.size(temp)==#updated,"Incomplete startup file")
    local backup=path..".before-teleposer"
    while fs.exists(backup) do backup=backup.."-old" end
    local hadFile=fs.exists(path)
    if hadFile then assert(fs.rename(path,backup)) end
    local saved,why=fs.rename(temp,path)
    if not saved and hadFile then assert(fs.rename(backup,path)) end
    assert(saved,why)
  end
  print(option=="--autostart" and "Startup enabled" or "Startup disabled")
  return
end

local cwd,oldPath=shell.getWorkingDirectory(),package.path
assert(shell.setWorkingDirectory(home))
package.path=home.."/?.lua;"..oldPath
local ok,result=pcall(function() return assert(loadfile(home.."/main.lua"))(option) end)
package.path=oldPath
shell.setWorkingDirectory(cwd)
if not ok then error(result,0) end
return result
