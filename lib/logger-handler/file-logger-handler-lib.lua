local fs = require("filesystem")
local handler = {}

function handler:newFormConfig(c)
  return self:new(c.logLevel,c.messageFormat,c.filePath)
end

function handler:new(level,format,path)
  return setmetatable({logLevel=level,messageFormat=format,filePath=path},{__index=self})
end

function handler:log(_,_,message)
  local path=require("shell").resolve(self.filePath)
  if fs.exists(path) and fs.size(path)>=65536 then
    local old=path..".1"
    if fs.exists(old) then
      assert(not fs.isDirectory(old))
      assert(fs.remove(old))
    end
    assert(not fs.isDirectory(path))
    assert(fs.rename(path,old))
  end
  local file=assert(io.open(path,"a"))
  file:write(message,"\n")
  file:close()
end

return handler
