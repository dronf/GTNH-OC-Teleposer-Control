local handler = {}

function handler:newFormConfig(c)
  return self:new(c.logLevel,c.messageFormat,c.discordWebhookUrl)
end

function handler:new(level,format,url)
  return setmetatable({logLevel=level,messageFormat=format,discordWebhookUrl=url},{__index=self})
end

function handler:log(logger,_,message)
  if not self.discordWebhookUrl or self.discordWebhookUrl=="" then return end
  local body=require("unicode").sub(logger.name.." - "..message,1,950)
  local escaped=body:gsub('[%c"\\]',function(c) return string.format("\\u%04x",c:byte()) end)
  local response=require("internet").request(self.discordWebhookUrl,
    '{"allowed_mentions":{"parse":[]},"content":"'..escaped..'"}',{["Content-Type"]="application/json"})
  local ok=pcall(function() for _ in response do end end)
  if not ok then pcall(function() response.close() end) end
end

return handler
