-- dronf Teleposer Control updater
local fs=require("filesystem")
local path=assert(os.tmpname())
local url="https://raw.githubusercontent.com/dronf/GTNH-OC-Teleposer-Control/main/install.lua"
local ok,reason=pcall(function()
  assert(assert(loadfile("/bin/wget.lua"))("-f",url,path))
  local installer=assert(loadfile(path,"t"))
  assert(installer(),"Incomplete installer")
end)
fs.remove(path)
if not ok then error(reason,0) end
