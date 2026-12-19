local component = require("component")
local unicode = require("unicode")
local ui = {}
ui.__index = ui
ui.pageSize = 32

local function fit(s, width)
  s = tostring(s or ""):gsub("%c", " ")
  if unicode.wlen(s) <= width then return s end
  local n = math.min(width - 3, unicode.len(s))
  while unicode.wlen(unicode.sub(s, 1, n)) > width - 3 do n = n - 1 end
  return unicode.sub(s, 1, n) .. "..."
end

local bg, white, muted = 0x101820, 0xFFFFFF, 0xAAB8C5
local active, disabled, accent = 0x245A78, 0x252C34, 0x8FE3C1
local function inside(r, x, y)
  return x >= r.x and x < r.x+r.w and y >= r.y and y < r.y+r.h
end

function ui:new(controller, config, version)
  return setmetatable({gpu=component.gpu, controller=controller, colors=config.colors or {},
    version=version, buttons={}, cache={}},self)
end

function ui:init()
  local w,h = self.gpu.maxResolution()
  assert(w>=100 and h>=50, "Tier 3 screen and GPU needed. Set touchInterface = false for text mode")
  self.address = assert(self.gpu.getScreen(), "GPU has no screen")
  self.screen = component.proxy(self.address)
  self.precise = self.screen.isPrecise()
  self.screen.setPrecise(false)
  self.gpu.setResolution(100,50)
  self.gpu.setBackground(bg)
  self.gpu.fill(1,1,100,50," ")
end

function ui:close()
  if self.screen and self.precise ~= nil then self.screen.setPrecise(self.precise) end
end

-- Keep the grid stable during a transfer. Only changed rectangles are repainted.
function ui:paint(x,y,w,h,label,color,fg,left)
  local key = y*100+x
  local old = self.cache[key]
  label = fit(label,w)
  if old and old.label==label and old.color==color and old.fg==fg then return end
  local gpu = self.gpu
  gpu.setBackground(color)
  gpu.setForeground(fg)
  gpu.fill(x,y,w,h," ")
  if label ~= "" then
    gpu.set(x+(left and 0 or math.floor((w-unicode.wlen(label))/2)),y+math.floor(h/2),label)
  end
  self.cache[key] = {label=label,color=color,fg=fg}
end

function ui:button(x,y,w,h,label,action,color,index)
  self:paint(x,y,w,h,label,action and color or disabled,action and white or muted)
  if action then
    self.buttons[#self.buttons+1]={x=x,y=y,w=w,h=h,action=action,index=index}
  end
end

function ui:hit(address,x,y,button)
  if address==self.address and button==0 then
    for _,r in ipairs(self.buttons) do
      if inside(r,x,y) then return r.action,r.index end
    end
  end
end

function ui:status(s)
  self:paint(3,44,96,1,s.status,bg,s.failed and 0xFFAD86 or accent,true)
  self:paint(3,45,96,1,s.detail,bg,white,true)
end

function ui:draw(s)
  local c = self.controller
  local list = c.telepositionFocuses
  self.buttons={}
  self:paint(3,2,78,1,"TELEPOSER CONTROL   /   v"..self.version,bg,white,true)
  self:paint(3,3,78,1,#list.." destinations   /   Page "..s.page.." of "..s.pages,bg,muted,true)
  self:button(86,1,13,3,"Quit","quit",0x573C4D)
  for cell=1,self.pageSize do
    local i=(s.page-1)*self.pageSize+cell
    local f=list[i]
    local label,color,action="-",active,nil
    if f then
      local prefix = (f.favorite and "* " or "") .. (f.area>1 and f.area.."x " or "")
      if f.blocked then prefix="LOCK "..f.area.."x " end
      -- Physical slot remains visible even for duplicate or shortened names.
      label=fit(prefix..f.slot.."  "..f.name,20)
      color=self.colors[f.category] or active
      if not (f.blocked or c.locked or c.stale) then action="teleport" end
    end
    self:button(3+((cell-1)%4)*24,4+math.floor((cell-1)/4)*5,22,4,label,action,color,i)
  end
  local note = "* Favorite   /   Numbers show chest slots"
  if c.locked then note="LOCKED   /   Inspect the pad, then use Recover"
  elseif c.stale then note="Destinations unavailable. Scan storage to retry."
  elseif #list==0 then note="No focuses found. Add named focuses to the chest."
  else
    if c.hidden>0 then note=note.."   /   Missing NBT" end
    if c.duplicate>0 then note=note.."   /   Duplicate names" end
    if c.blocked>0 then note=note.."   /   Area locked" end
  end
  self:paint(3,43,96,1,note,bg,muted,true)
  self:status(s)
  self:button(3,47,22,3,"< Previous",s.page>1 and "previous",active)
  self:button(27,47,22,3,"Scan storage",not c.locked and "scan",active)
  self:button(51,47,22,3,"Recover",c.locked and "recover",0x935225)
  self:button(75,47,22,3,"Next >",s.page<s.pages and "next",active)
  self:paint(3,50,96,1,"One tap activates   /   S Scan   /   Left and Right Page   /   R Recover   /   Q Quit",bg,muted,true)
end

return ui
