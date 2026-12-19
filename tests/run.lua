-- Run from the repo root. No live files or network requests are used for simulated installs.
local total=0
local function check(ok,why)
  assert(ok,why)
  total=total+1
end
local realOpen=io.open
local files={}
local fs={}
package.loaded.filesystem=fs
package.loaded.shell={resolve=function(path) return path end}
function fs.exists(p) return files[p]~=nil end
function fs.remove(p) files[p]=nil;return true end
function fs.size(p) return #(files[p] or "") end
function fs.lastModified() return 1700000000000 end
function fs.isDirectory() return false end
io.open=function(path,mode)
  if mode=="rb" and not files[path] then return nil,"missing" end
  if mode=="wb" then files[path]="" end
  return {read=function() return files[path] end,close=function() end,
    write=function(_,...) files[path]=(files[path] or "")..table.concat({...});return true end}
end
local saved={}
package.loaded.serialization={
 serialize=function(record) saved[#saved+1]=record; return tostring(#saved) end,
 unserialize=function(key) return saved[tonumber(key)] end
}
local function focus(name,tag,kind)
  return {name="AWWayofTime:"..(kind or "telepositionFocus"),size=1,damage=0,label=name or "Home",tag=tag}
end
local chest,slot,level,high,mode,moves,history
local movedTag
local storageSide=1 -- Custom layout until the main program loads the factory config.
local tp={address="transposer-A"}
local rs={address="redstone-B"}
local component={transposer=tp,redstone=rs}
function component.isAvailable(name) return component[name]~=nil end
package.loaded.component=component
function tp.getInventoryName(side)
  return (side~=5 or mode=="wrong") and "tile.chest" or "tile.bloodTeleposer"
end
function tp.getInventorySize() return mode=="large" and 27 or 1 end
function tp.getStackInSlot(side,i)
  if side~=5 then return chest[i] end
  return slot
end
function tp.getAllStacks(side)
  assert(side==storageSide, "Storage side does not face the chest")
  if mode=="offline" then return nil,"disconnected" end
  local stacks={}
  for i,v in pairs(chest) do stacks[i-1]=v end
  stacks[100]={}
  return {getAll=function()return stacks end}
end
function tp.transferItem(from,to,count,a,b)
  moves=moves+1
  assert(count==1)
  if from~=5 then
    assert(from==storageSide and to==5 and b==1 and not slot)
    if mode=="insert" then return 0 end
    if mode=="race" then chest[a]=focus("Home","B") end
    slot,chest[a]=chest[a],nil
    if mode=="tagcopy" or mode=="blockedcopy" then slot.tag=movedTag end
    history[#history+1]=a
  else
    assert(level==0 and from==5 and a==1 and to==storageSide and not chest[b])
    if mode=="blocked" or mode=="blockedcopy" then return 0 end
    chest[b],slot=slot,nil
  end
  return 1
end
function rs.getOutput() return level end
function rs.setOutput(side,value)
  assert(side==1, "Redstone I/O must face up")
  if mode=="reset" and value==0 and level==15 then error("line disconnected") end
  level=value
  if level==15 then
    assert(slot)
    high=high+1
    if mode=="pulse" then error("high uncertain") end
  end
end
local function reset()
  files,chest,slot,level,high,mode,moves,history={},{[1]=focus("Home","A"),[27]=focus("Farm","F")},nil,0,0,"",0,{}
end
local function new(options)
  local c=require("src.teleposer"):new(5,1,1)
  c:configure(options or {})
  assert(c:start())
  return c
end
local fixture = dofile("tests/nbt-fixtures.lua")
local nbt = require("src.nbt")
check(nbt.canonical(fixture.a) == nbt.canonical(fixture.b), "Equivalent NBT failed")
check(nbt.canonical(fixture.a) == nbt.canonical(fixture.stored), "Stored DEFLATE block failed")
check(nbt.canonical(fixture.a) ~= nbt.canonical(fixture.c), "Changed destination matched")
local badCRC=fixture.a:sub(1,-9)..string.char((fixture.a:byte(-8)+1)%256)..fixture.a:sub(-7)
check(not pcall(nbt.canonical,badCRC), "Incorrect gzip checksum accepted")
check(not pcall(nbt.canonical, fixture.a:sub(1,20)), "Truncated NBT accepted")
check(not pcall(nbt.canonical, "not gzip"), "Invalid NBT accepted")
os.sleep=function() if mode=="sleep" then error("interrupted") end end
reset()
chest[5]={name="minecraft:stone",size=1}
local c=new()
check(#c.telepositionFocuses==2 and c.telepositionFocuses[2].slot==27,"Sparse slots/filter")
for _,i in ipairs({-1,0,1.5,3,"1"}) do
  check(not c:teleport(i) and moves==0,"Invalid index")
end
check(c:teleport(2) and history[1]==27 and chest[27].tag=="F" and high==1 and level==0,"Round trip")
-- A bulk scan uses an ItemStack copy. NBT compound ordering can differ from
-- a direct read even when both represent the same destination.
reset()
chest[1].tag=fixture.a
local originalBulk=tp.getAllStacks
function tp.getAllStacks(side)
  local stacks=originalBulk(side).getAll()
  if stacks[0] then
    local copy={}
    for k,v in pairs(stacks[0]) do copy[k]=v end
    copy.tag=fixture.b
    stacks[0]=copy
  end
  return {getAll=function() return stacks end}
end
c=new()
local scanOK, changed = c:scanTelepositionFocuses()
check(scanOK and not changed, "Equivalent bulk tags marked changed")
check(c:teleport(1) and high==1 and chest[1].tag==fixture.a, "Equivalent tags blocked transfer")
reset();chest[1].tag=fixture.a;c=new();mode="tagcopy";movedTag=fixture.b
check(c:teleport(1) and high==1 and chest[1].tag==fixture.b, "Equivalent copied tag blocked return")
reset();chest[1].tag=fixture.a;c=new();mode="blockedcopy";movedTag=fixture.b
check(not c:teleport(1) and c.locked and slot.tag==fixture.b, "Recovery setup failed")
mode=""
local recovered=require("src.teleposer"):new(5,1,1)
check(not recovered:start() and recovered:recover() and chest[1].tag==fixture.b,
  "Equivalent copied tag blocked recovery after restart")
reset();chest[1].tag=fixture.a;c=new();chest[1].tag=fixture.c
check(not c:teleport(1) and high==0 and moves==0, "Different destination was allowed")
tp.getAllStacks=originalBulk
for _,kind in ipairs({"wrong","large","occupied","insert","stale","retag","race","removed"}) do
  reset(); c=new();mode=kind
  if kind=="occupied" then slot=focus("Other","Z") end
  if kind=="stale" then chest[1].label="Changed" end
  if kind=="retag" then chest[1].tag="B" end
  if kind=="removed" then chest[1]=nil end
  check(not c:teleport(1) and high==0 and level==0,"Unexpected pulse "..kind)
  if kind=="race" then check(not c:recover() and slot.tag=="B","Moved unknown replacement") end
end
for _,kind in ipairs({"sleep","pulse"}) do
  reset(); c=new(); mode=kind
  check(not c:teleport(1) and level==0 and chest[1] and not slot,"Pulse cleanup "..kind)
end
reset(); c=new(); mode="reset"
local ok,status,detail=c:teleport(1)
check(not ok and c.locked and level==15 and status:find("HIGH") and status:find("Focus left"),"Live output warning")
check(not c:teleport(2) and high==1,"Retry on live line")
mode=""
check(c:recover() and level==0 and chest[1] and not slot and high==1,"Recover without re-pulsing")
reset(); c=new(); mode="blocked"
ok,status=c:teleport(1)
check(not ok and status:find("Pulse sent") and c.locked and level==0,"Post-pulse failure")
mode=""
local restarted=require("src.teleposer"):new(5,1,1)
check(not restarted:start() and restarted.locked,"Restart ignored pending transfer")
chest[1]=focus("Wrong","B")
check(not restarted:recover() and slot and chest[1].tag=="B","Overwrite on recovery")
chest[1]=nil
check(restarted:recover() and chest[1].tag=="A" and high==1,"Restart recovery")
reset();chest[1].tag=nil;c=new();mode="blocked";c:teleport(1);mode=""
check(not c:recover() and slot,"Untagged recovery")
slot=nil;check(c:recover(),"Manual return did not unlock")
reset()
for i,k in ipairs({"enhanced","reinforced","demonic"}) do chest[i]=focus(k,k,k.."TelepositionFocus") end
c=new({favorites={"Farm","reinforced"},categories={Farm="Base"}})
check(c.telepositionFocuses[1].category=="Base" and c.telepositionFocuses[2].slot==2,"Favorite order")
check(c.blocked==3 and not c:teleport(2) and high==0,"Area lock")
c=new({allowAreaFocuses=true})
check(c:teleport(1) and high==1,"Explicit area setting")
mode="offline"
check(not c:scanTelepositionFocuses() and c.stale and #c.telepositionFocuses==0,"Stale scan")
check(not c:teleport(1) and high==1,"Stale activation")
mode=""
check(c:scanTelepositionFocuses() and not c.stale,"Rescan recovery")
reset();chest[1].tag=nil;chest[2]=focus("Home",nil);c=new()
check(not c:teleport(1) and high==0,"Untagged duplicate accepted")
reset();c=new();mode="insert";c:teleport(1)
check(not c.locked and not files["pending.dat"],"Rejected insertion left a journal")
local log=require("lib.logger-lib"):new("Test",0,{})
check(log:formatMessage("{Message}","warning","100% %1 done")=="100% %1 done","Log percent")
local logged=false
log.handlers={{logLevel="warning",messageFormat="{Message}",log=function()error("disk full")end},
  {logLevel="warning",messageFormat="{Message}",log=function() logged=true end}}
log:warning("test");check(logged,"One handler blocked the next")

package.loaded.unicode=dofile("tests/touch-ui.lua")
local now,precise,w,h,screen,events,listeners,quitting=0,true,160,50,{}, {},{},false
local gpu={}
component.gpu=gpu
function gpu.maxResolution()return 160,50 end
function gpu.getScreen()return "wall" end
function gpu.getResolution()return w,h end
function gpu.setResolution(x,y) w,h=x,y end
function gpu.getBackground()return 0 end
function gpu.getForeground()return 0xffffff end
function gpu.setForeground()end
function gpu.setBackground()end
function gpu.fill(x,y,a,b)
  assert(x>0 and y>0 and x+a-1<=w and y+b-1<=h,"Out of bounds fill")
end
function gpu.set(x,y,s)
  assert(x>0 and y>0 and x+package.loaded.unicode.wlen(s)-1<=w and y<=h,"Out of bounds text")
  screen[#screen+1]=s
end
function component.proxy(address)
  assert(address=="wall")
  return {isPrecise=function()return precise end,setPrecise=function(value)precise=value end}
end
package.loaded.computer={uptime=function()return now end}
package.loaded.term={clear=function()end}
package.loaded.sides={east=5,up=1,down=0,north=2}
package.loaded.keyboard={keys={q=16,left=203,right=205,s=31,r=19,enter=28,back=14,numpadenter=156}}
local function emit(...)
  for _,listener in pairs(listeners) do
    if listener[1]==(...) then listener[2](...) end
  end
  return ...
end
package.loaded.event={
  listen=function(name,fn) local i=#listeners+1;listeners[i]={name,fn};return i end,
  cancel=function(id)listeners[id]=nil end,
  pull=function()
    local e=assert(table.remove(events,1),"Event loop did not quit")
    if type(e)=="function" then return e() end
    return emit(table.unpack(e))
  end
}
os.sleep=function(t)
  now=now+t
  if t==0.2 and quitting then emit("key_down","kbd",113,16) end
end
local function fillChest()
  reset()
  chest={}
  for i=1,54 do chest[i*2]=focus("Place "..i,"tag"..i) end
  chest[2].label=string.rep("ç•Œ",50)
end
fillChest()
c=new()
local view=require("src.touch-ui"):new(c,{},"1.2.0")
view:init()
check(w==100 and h==50 and not precise,"Display init")
local state={page=1,pages=2,status="Ready",detail=""}
view:draw(state)
local firstFocus=c.telepositionFocuses[1]
local originalName=firstFocus.name
firstFocus.name="East"
firstFocus.area=3
firstFocus.favorite=1
view:draw(state)
local function rendered(label)
  for _,text in ipairs(screen) do if text==label then return true end end
  return false
end
check(rendered("* 2  3x East"),"Area size should follow chest slot")
firstFocus.blocked=true
view:draw(state)
check(rendered("* 2  3x LOCK East"),"Locked area label")
check(not view:hit("wall",3,4,0),"Locked area button must stay inactive")
firstFocus.name=originalName
firstFocus.area=1
firstFocus.favorite=nil
firstFocus.blocked=false
view:draw(state)
check(view.pageSize==36,"Touch page size")
for i=1,36 do
  local x,y=3+((i-1)%4)*24,4+math.floor((i-1)/4)*4
  local action,index=view:hit("wall",x+21,y+2,0)
  check(action=="teleport" and index==i,"Hit area "..i)
end
check(not view:hit("wall",3,7,0),"Gap between destination rows")
check(not view:hit("other",3,4,0) and not view:hit("wall",3,4,1) and not view:hit("wall",25,4,0),"Invalid hit")
check(not view:hit("wall",3,47,0),"First page previous")
local initial=#screen;view:draw(state);check(#screen==initial,"Idle repaint")
state.page=2;view:draw(state)
local firstAction,firstIndex=view:hit("wall",3,4,0)
local lastAction,lastIndex=view:hit("wall",27,20,0)
check(firstAction=="teleport" and firstIndex==37 and lastAction=="teleport" and lastIndex==54,
  "Second page must map to destinations 37 through 54")
check(not view:hit("wall",75,47,0) and not view:hit("wall",51,20,0),"Last page blanks")
view:close()
gpu.setResolution(160,50)
for _,count in ipairs({0,1,35,36,37,54,72,73}) do
  reset();chest={}
  for i=1,count do chest[i]=focus("D"..i,tostring(i)) end
  c=new()
  local pages=math.max(1,math.ceil(count/36))
  local v=require("src.touch-ui"):new(c,{},"1.2.0")
  v:init()
  v:draw({page=pages,pages=pages})
  local enabled=0
  for _,b in ipairs(v.buttons) do if b.action=="teleport" then enabled=enabled+1 end end
  check(enabled==count-36*(pages-1),"Partial page "..count)
  v:close()
end
gpu.setResolution(160,50)
fillChest()
local oldPrint,oldWrite=print,io.write
print=function()end
io.write=function()end
local function tap(x,y) return {"touch","wall",x,y,0} end
local function key(ch,code) return {"key_down","kbd",ch,code} end
local function launch(...) return assert(loadfile("main.lua"))(...) end
storageSide=2 -- The default station has its chest north and cable below.
level=15
launch("--check")
check(level==15 and moves==0,"Diagnostic writes")
events={{"thread_exit"},tap(75,47),tap(27,20),tap(27,20),tap(86,1)}
launch()
check(high==1 and history[1]==108 and chest[108].tag=="tag54","Double tap/page 2 routing")
check(precise and w==160 and h==50 and next(listeners)==nil,"Exit cleanup")
fillChest()
events={tap(75,36),tap(86,1)}
launch()
check(high==1 and history[1]==72,"Last destination on first page")
fillChest()
events={tap(75,47),tap(3,4),tap(86,1)}
launch()
check(high==1 and history[1]==74,"First destination on second page")
fillChest();quitting=true
events={tap(3,5)}
launch()
check(high==1 and moves==2 and level==0 and chest[2] and not slot,"Quit interrupted transfer")
quitting=false
reset()
events={function() now=now+6;chest[2]=focus("New","added") end,
  tap(27,5),function() now=now+2 end,tap(27,5),key(113,16)}
launch()
check(high==1 and history[1]==2,"Auto refresh and stale hit suppression")
reset();mode="blocked"
events={tap(3,5),function()mode="";return emit("touch","wall",51,47,0)end,tap(86,1)}
launch()
check(moves==3 and high==1 and chest[1] and not slot,"Recover touch")
reset()
events={function()mode="offline";return emit("touch","wall",27,47,0)end,
  tap(3,5),function()mode="";return emit("touch","wall",27,47,0)end,
  function()now=now+2 end,tap(3,5),tap(86,1)}
launch()
check(high==1 and chest[1] and not slot,"Failed scan or retry")
reset()
local realReset=rs.setOutput
local stderr=io.stderr
io.stderr={write=function()end}
events={function()
  rs.setOutput=function()error("redstone removed")end
  return emit("key_down","kbd",113,16)
end}
launch()
check(precise and w==160 and h==50,"Reset error skipped display cleanup")
rs.setOutput=realReset
io.stderr=stderr
local readConfig=dofile
_G.dofile=function(name)
  local x=readConfig(name)
  if name=="config.lua" then x.touchInterface=false end
  return x
end
reset()
events={key(49,2),key(13,28),key(4,32)}
launch()
check(high==1 and chest[1] and not slot,"Text activation and EOF")
_G.dofile=readConfig
io.open,print,io.write=realOpen,oldPrint,oldWrite
dofile("tests/installer.lua")(check)
print(total.." regression checks passed")
