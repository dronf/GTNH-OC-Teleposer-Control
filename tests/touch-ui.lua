-- GPU and input regression checks, run by tests/run.lua.
local checks = 0
local function check(ok, why) assert(ok, why); checks = checks + 1 end
local function chars(s)
  local out = {}
  for c in s:gmatch('[%z\1-\127\194-\244][\128-\191]*') do out[#out+1] = c end
  return out
end
local unicode = {}
function unicode.len(s) return #chars(s) end
function unicode.sub(s,a,b) return table.concat(chars(s), '', a, b) end
function unicode.wlen(s)
  local width = 0
  for _,c in ipairs(chars(s)) do width = width + ((c:byte() >= 228) and 2 or 1) end
  return width
end
local now, precise, draws, pushes = 10, true, {}, {}
local gpu = {}
function gpu.maxResolution() return 160, 50 end
function gpu.getScreen() return 'bound-screen' end
function gpu.setResolution(w,h) check(w == 100 and h == 50, 'Wrong touch resolution') end
function gpu.setBackground() end
function gpu.setForeground() end
function gpu.fill(x,y,w,h,value)
  assert(x >= 1 and y >= 1 and x+w-1 <=100 and y+h-1<=50, 'Fill out of bounds')
end
function gpu.set(x,y,s)
  assert(x>=1 and y>=1 and x+unicode.wlen(s)-1<=100 and y<=50, 'Text out of bounds')
  draws[#draws+1] = {x=x,y=y,text=s}
end
package.loaded.component = {gpu=gpu, proxy=function(address)
  check(address == 'bound-screen', 'Wrong screen proxy')
  return {isPrecise=function() return precise end, setPrecise=function(value) precise=value end}
end}
package.loaded.unicode = unicode
package.loaded.computer = {uptime=function() return now end}
package.loaded.event = {push=function(name) pushes[#pushes+1]=name end}
local warnings, attempts, scanError = {}, {}, false
local controller = {telepositionFocuses={}}
local function populate(n)
  controller.telepositionFocuses = {}
  for i=1,n do controller.telepositionFocuses[i]={name='Destination '..i} end
end
function controller:scanTelepositionFocuses()
  if scanError then error('Storage disconnected') end
  populate(0)
end
function controller:teleport(index)
  attempts[#attempts+1]=index
  if index==26 then return false, 'Could not return focus' end
  if index==27 then error('Component disconnected') end
  return true
end
local UI = require('src.touch-ui')
local view = UI:new(controller, {warning=function(_,s) warnings[#warnings+1]=s end})
view:init()
check(not precise, 'Precise mode must be off for cell hit testing')
local function click(action,index)
  for _,r in ipairs(view.buttons) do
    if r.action==action and (index==nil or r.index==index) then
      view:handle('touch','bound-screen',r.x,r.y,0); return true
    end
  end
  return false
end
for _,n in ipairs({0,1,24,25,48,54}) do
  populate(n); view.page=1; view:draw()
  check(view:pageCount()==math.max(1,math.ceil(n/24)), 'Page count incorrect')
  local buttons=0
  for _,r in ipairs(view.buttons) do if r.action=='teleport' then buttons=buttons+1 end end
  check(buttons==math.min(n,24), 'Incorrect active destination count')
  check(not click('previous'), 'Previous enabled on first page')
end
populate(54);view:draw()
for i=1,24 do
  local r=view.buttons[i]
  check(r.index==i and r.x==3+((i-1)%4)*24 and r.y==5+math.floor((i-1)/4)*6, 'Grid mapping wrong')
end
check(click('next') and view.page==2, 'Next page failed')
check(view.buttons[1].index==25, 'Second page starts with wrong destination')
now=now+2;check(click('teleport',25) and attempts[#attempts]==25, 'Touch activated wrong focus')
local count=#attempts
click('teleport',25)
check(#attempts==count, 'Double tap caused a second activation')
local r=view.buttons[1]
now=now+2
view:handle('touch','other-screen',r.x,r.y,0)
view:handle('touch','bound-screen',r.x,r.y,1)
view:handle('touch','bound-screen',r.x+r.width,r.y,0)
check(#attempts==count, 'Other screen, right-click, or gutter activated destination')
view.busy=true; view:draw();check(#view.buttons==0, 'Buttons enabled during teleport')
view:activate('teleport',25);check(#attempts==count, 'Busy action accepted')
view.busy=false;view:draw()
now=now+2;click('teleport',26)
check(view.failed and view.status=='Teleport failed' and #warnings==1, 'Transfer failure hidden')
now=now+2;click('teleport',27)
check(view.failed and #warnings==2, 'Thrown component error not displayed')
check(click('next') and view.page==3, 'Third page failed')
check(not click('next'), 'Next enabled on final page')
local destinationCount=0
for _,b in ipairs(view.buttons) do if b.action=='teleport' then destinationCount=destinationCount+1 end end
check(destinationCount==6, 'Final page must only activate six destinations')
now=now+2;click('scan')
check(view.page==1 and view:pageCount()==1 and #controller.telepositionFocuses==0, 'Scan did not reset page')
now=now+2;scanError=true;click('scan')
check(view.failed and view.status=='Storage scan failed', 'Scan failure hidden')
click('quit');check(pushes[#pushes]=='exit', 'Quit did not signal shutdown')
populate(54);view.page=2;view:draw()
view:handle('key_down','keyboard',0,203);check(view.page==1, 'Left arrow failed')
view:handle('key_down','keyboard',0,205);check(view.page==2, 'Right arrow failed')
-- Unicode, newlines, and extreme label/status lengths must stay within the screen.
controller.telepositionFocuses[25].name=string.rep('界',70)..'\nmore'
view.detail=string.rep('x',400);view:draw()
view:close();check(precise, 'Original precise setting not restored')
local names={'Main Base','Factory','Blood Altar','Storage','Processing','Power Plant',
  'Oil Field','Quarry','Tree Farm','Crop Farm','Spaceport','Moon Base',
  'Mars Base','Asteroid Mine','Nether Hub','End Portal','Village','Trading Hall',
  'Thaumcraft','Botania','Mob Farm','Reactor','Workshop','Home'}
populate(54)
for i,name in ipairs(names) do controller.telepositionFocuses[i].name=name end
view.page=1;view.status='Touch a destination to teleport';view.detail='';view.failed=false
view:draw()
print(checks .. ' touch UI assertions passed (all GPU writes also checked for bounds)')
