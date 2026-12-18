local fs = require("filesystem")
local logger = {}
local levels = {debug=0,info=1,warning=2,error=3}

function logger:newFormConfig(config)
  return self:new(config.name,config.timeZone,config.handlers)
end

function logger:new(name,zone,handlers)
  return setmetatable({name=name,offset=(zone or 0)*3600,handlers=handlers or {}},{__index=self})
end

function logger:getTime(format)
  local file=io.open("/tmp/teleposer-clock","w")
  if not file then return "time unavailable" end
  file:close()
  return os.date(format,math.floor(fs.lastModified("/tmp/teleposer-clock")/1000)+self.offset)
end

function logger:formatMessage(format,level,message)
  return (format:gsub("{Time:([^}]+)}",function(fmt) return self:getTime(fmt) end)
    :gsub("{LogLevel}",level):gsub("{Message}",function() return message end))
end

function logger:log(level,message)
  for _,handler in ipairs(self.handlers) do
    -- A full disk or disconnected network must not take down other handlers.
    pcall(function()
      if levels[level]>=levels[handler.logLevel] then
        handler:log(self,level,self:formatMessage(handler.messageFormat,level,tostring(message)))
      end
    end)
  end
end

function logger:warning(message) self:log("warning",message) end
function logger:error(message) self:log("error",message) end
return logger
