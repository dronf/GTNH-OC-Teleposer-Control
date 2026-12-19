local component = require("component")
local computer = require("computer")
local event = require("event")
local term = require("term")
local keyboard = require("keyboard")
local option = ...
-- OpenOS keeps loaded modules across invocations. Reload only our own modules.
for _,name in ipairs({"src.teleposer","src.touch-ui","src.nbt","lib.inflate","lib.logger-lib",
    "lib.logger-handler.discord-logger-handler-lib","lib.logger-handler.file-logger-handler-lib"}) do
  package.loaded[name] = nil
end
local config = dofile("config.lua")
local version = dofile("version.lua").programVersion
local c = config.teleposer
c:configure(config)
local gpu = component.gpu
local function diagnostics()
  print("Teleposer Control v"..version)
  for _,line in ipairs(c:diagnostics()) do print(line) end
  if config.enableAutoUpdate then print("Legacy auto-update ignored. Use teleposer-update.") end
end
if option=="--check" then diagnostics(); return end
if option=="--recover" then
  local ok, status, detail = c:recover()
  print(status,detail)
  return ok
end

local refresh = config.refreshSeconds or 5
assert(type(refresh)=="number" and (refresh==0 or refresh>=1), "refreshSeconds must be 0 or at least 1")
local width,height = gpu.getResolution()
local fg,bg = gpu.getForeground(),gpu.getBackground()
local ui,quit,keyListener,tapListener
local s={page=1, pages=1, status="", detail="", input="", readyAt=0}
local touchLib = config.touchInterface~=false and require("src.touch-ui") or nil
local pageSize = touchLib and touchLib.pageSize or math.max(1,height-6)

local function draw()
  local list = c.telepositionFocuses
  s.pages = math.max(1,math.ceil(#list/pageSize))
  s.page = math.min(s.pages,math.max(1,s.page))
  if ui then return ui:draw(s) end
  term.clear()
  print("Teleposer Control v"..version.."   Page "..s.page.."/"..s.pages)
  if #list==0 then print(c.stale and "Storage unavailable" or "No focuses found") end
  for i=(s.page-1)*pageSize+1,math.min(#list,s.page*pageSize) do
    local f=list[i]
    print(i.."  ["..f.slot.."] "..(f.favorite and "* " or "")..f.name..(f.blocked and " (area locked)" or ""))
  end
  print(s.status)
  print(s.detail)
  io.write("Number or p# + Enter | S scan | R recover | Q quit > "..s.input)
end

local function result(ok,status,detail,quiet)
  s.status,s.detail,s.failed=status,detail or "",not ok
  draw()
  if not ok and not quiet and config.logger then
    pcall(config.logger.warning,config.logger,status.." "..s.detail)
  end
end

local function scan(auto)
  local wasStale=c.stale
  local ok,change=c:scanTelepositionFocuses()
  if not ok then
    if not auto or not wasStale then result(false,"Storage unavailable",change) end
    return
  end
  if auto and not change then return end
  if not auto then s.page=1 end
  s.input=""
  result(true,"Storage refreshed",c.locked and "Station locked. Inspect pad and use Recover." or "")
  -- Reject a tap aimed at a cell that just changed underneath it.
  s.readyAt=computer.uptime()+1
end

local function activate(action,index)
  if action=="quit" then quit=true; return end
  if action=="previous" or action=="next" or action=="page" then
    s.input=""
    s.page=index or s.page+(action=="previous" and -1 or 1)
    draw()
    return
  end
  if action=="scan" and c.locked then return end
  if action=="recover" and c.locked then
    result(c:recover())
  elseif action=="scan" then
    scan(false)
    return
  elseif action=="teleport" then
    if computer.uptime()<s.readyAt then
      if not ui then draw() end
      return
    end
    if ui then ui:status({status="Activating destination...",detail=""}) end
    result(c:teleport(index))
  else return end
  s.readyAt=computer.uptime()+1
end

local function key(char,code)
  if code==keyboard.keys.q or char==4 then quit=true
  elseif code==keyboard.keys.left then activate("previous")
  elseif code==keyboard.keys.right then activate("next")
  elseif code==keyboard.keys.s then s.input=""; activate("scan")
  elseif code==keyboard.keys.r then s.input=""; activate("recover")
  elseif not ui then
    if code==keyboard.keys.enter or code==keyboard.keys.numpadenter then
      local input=s.input
      s.input=""
      local page=tonumber(input:match("^p(%d+)$"))
      local i=tonumber(input)
      if page and page>=1 and page<=s.pages then activate("page",page)
      elseif i and i>=1 and i<=#c.telepositionFocuses then activate("teleport",i)
      else result(false,"Invalid destination or page","",true) end
    elseif code==keyboard.keys.back then s.input=s.input:sub(1,-2); draw()
    elseif char and char>0 and char<128 and #s.input<7 then
      local ch=string.char(char):lower()
      if ch:match("%d") or (ch=="p" and s.input=="") then s.input=s.input..ch; io.write(ch) end
    end
  end
end

local function run()
  diagnostics()
  os.sleep(1.5)
  if config.touchInterface~=false then
    ui=touchLib:new(c,config,version)
    ui:init()
  end
  -- A quit request received by os.sleep during a pulse must never kill the transfer.
  keyListener=event.listen("key_down",function(_,_,char,code)
    if code==keyboard.keys.q or char==4 then quit=true end
  end)
  tapListener=event.listen("touch",function(_,address,x,y,button)
    if ui and ui:hit(address,x,y,button)=="quit" then quit=true end
  end)
  local ready,status,detail=c:start()
  if ready and not ui then status="Enter a destination number" end
  result(ready,status,detail)
  local nextScan=computer.uptime()+refresh
  while not quit do
    local timeout=refresh>0 and math.max(0,nextScan-computer.uptime()) or nil
    local name,address,x,y,button=event.pull(timeout)
    if quit or name=="interrupted" then break end
    if name=="touch" and ui then activate(ui:hit(address,x,y,button))
    elseif name=="key_down" then key(x,y) end
    if refresh>0 and computer.uptime()>=nextScan then
      if not quit and not c.locked and s.input=="" then scan(true) end
      nextScan=computer.uptime()+refresh
    end
  end
end

local success,err=pcall(run)
local function cleanup(fn,...)
  local ok,why=pcall(fn,...)
  if not ok then io.stderr:write(tostring(why).."\n") end
end
if keyListener then cleanup(event.cancel,keyListener) end
if tapListener then cleanup(event.cancel,tapListener) end
if c.rs then cleanup(c.resetOutput,c) end
if ui then cleanup(ui.close,ui) end
cleanup(gpu.setResolution,width,height)
cleanup(gpu.setForeground,fg)
cleanup(gpu.setBackground,bg)
cleanup(term.clear)
if not success then error(err,0) end
