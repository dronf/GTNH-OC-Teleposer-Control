local component = require("component")
local fs = require("filesystem")
local ser = require("serialization")
local nbt = require("src.nbt")
local controller = {}
controller.__index = controller
local journal = require("shell").resolve("pending.dat")
local tiers = {
  ["AWWayofTime:telepositionFocus"] = 1,
  ["AWWayofTime:enhancedTelepositionFocus"] = 3,
  ["AWWayofTime:reinforcedTelepositionFocus"] = 5,
  ["AWWayofTime:demonicTelepositionFocus"] = 7
}
local directions = {[0]="down","up","north","south","west","east"}

local function check(condition, message)
  if not condition then error(message, 0) end
  return condition
end

function controller:newFormConfig(c)
  return self:new(c.teleposerSide, c.storageSide, c.redstoneSide)
end

function controller:new(pad, chest, output)
  check(directions[pad] and directions[chest] and directions[output], "Check all three sides in config.lua")
  check(pad ~= chest, "Storage and teleposer must use different transposer sides")
  return setmetatable({teleposerSide=pad, storageSide=chest, redstoneSide=output,
    telepositionFocuses={}, favorites={}, categories={}, stale=true}, self)
end

function controller:configure(config)
  self.allowArea = config.allowAreaFocuses == true
  self.categories = config.categories or {}
  check(type(self.categories)=="table" and type(config.favorites or {})=="table", "Check categories and favorites")
  for _,color in pairs(config.colors or {}) do
    check(type(color)=="number" and color%1==0 and color>=0 and color<=0xffffff,"Invalid category color")
  end
  self.favorites = {}
  for i, name in ipairs(config.favorites or {}) do
    self.favorites[name] = i
  end
end

local function primary(kind)
  if component.isAvailable(kind) then return component[kind] end
end

function controller:connect()
  self.tp = primary("transposer")
  self.rs = primary("redstone")
end

local function sameTag(a, b)
  if a == b then return true end
  if type(a) ~= "string" or type(b) ~= "string" then return false end
  return nbt.canonical(a) == nbt.canonical(b)
end

local function matches(f, stack)
  return stack and stack.size == 1 and stack.name == f.itemName and stack.damage == f.damage
    and stack.label == f.name and sameTag(stack.tag, f.tag)
end

local function readSlot(tp, side, slot)
  local stack, reason = tp.getStackInSlot(side, slot)
  if not stack and reason then error(reason, 0) end
  if stack and (stack.size or 0) > 0 then return stack end
end

function controller:station()
  local tp = check(self.tp, "Missing transposer")
  local side = self.teleposerSide
  local name = tp.getInventoryName(side)
  check(name == "tile.bloodTeleposer" and tp.getInventorySize(side) == 1,
    "Expected tile.bloodTeleposer on " .. directions[side] .. ", found " .. tostring(name or "no inventory"))
  return readSlot(tp, side, 1)
end

function controller:resetOutput()
  local rs = check(self.rs, "Missing redstone I/O")
  rs.setOutput(self.redstoneSide, 0)
  check(rs.getOutput(self.redstoneSide) == 0, "Output still high")
end

local function snapshot(self)
  local tp = check(self.tp, "Missing transposer")
  local stacks, reason = tp.getAllStacks(self.storageSide)
  check(stacks, "Storage " .. directions[self.storageSide] .. " unavailable (" .. tostring(reason) .. ")")
  local list, count = {}, {}
  -- Bulk snapshots start at zero. Individual slot operations start at one.
  for k, stack in pairs(stacks.getAll()) do
    if type(k) == "number" and stack and tiers[stack.name] and stack.size == 1 then
      local name = check(stack.label, "Missing item label")
      count[name] = (count[name] or 0) + 1
      list[#list+1] = {name=name, itemName=stack.name, slot=k+1, damage=stack.damage,
        tag=stack.tag, area=tiers[stack.name], favorite=self.favorites[name], category=self.categories[name]}
    end
  end
  table.sort(list, function(a,b)
    if a.favorite ~= b.favorite then return (a.favorite or math.huge) < (b.favorite or math.huge) end
    return a.slot < b.slot
  end)
  local changed = self.stale or #list ~= #self.telepositionFocuses
  local hidden, duplicate, blocked = 0,0,0
  for i,f in ipairs(list) do
    f.duplicate = count[f.name] > 1
    f.blocked = f.area > 1 and not self.allowArea
    if f.blocked then blocked = blocked + 1 end
    if not f.tag then hidden = hidden + 1 end
    if f.duplicate then duplicate = duplicate + 1 end
    local old = self.telepositionFocuses[i]
    if not old or old.slot ~= f.slot or old.itemName ~= f.itemName or old.damage ~= f.damage
      or not sameTag(old.tag, f.tag) or old.name ~= f.name then changed = true end
  end
  self.hidden, self.duplicate, self.blocked = hidden, duplicate, blocked
  self.telepositionFocuses, self.stale = list, false
  return changed
end

function controller:scanTelepositionFocuses()
  local ok, result = pcall(snapshot, self)
  if not ok then
    self.stale = true
    self.telepositionFocuses = {}
    return false, tostring(result)
  end
  return true, result
end

function controller:diagnostics()
  self:connect()
  local lines = {}
  local function report(label, fn)
    local ok, result = pcall(fn)
    lines[#lines+1] = label .. "  " .. (ok and tostring(result or "missing") or tostring(result))
  end
  local tp, rs = self.tp, self.rs
  report("Transposer", function() return tp and tp.address end)
  report("Redstone", function() return rs and rs.address end)
  report("Storage / "..directions[self.storageSide], function()
    return tp and tp.getInventoryName(self.storageSide)
  end)
  report("Pad / "..directions[self.teleposerSide], function()
    local stack = self:station()
    return stack and ("Occupied by "..stack.label) or "Teleposer empty"
  end)
  report("Output / "..directions[self.redstoneSide], function() return rs and rs.getOutput(self.redstoneSide) end)
  report("Screen", function()
    local gpu = component.gpu
    local w,h = gpu.maxResolution()
    return tostring(gpu.getScreen()) .. "  " .. w .. "x" .. h .. (w>=100 and h>=50 and " touch ready" or " use text mode")
  end)
  report("Storage scan", function()
    local ok, err = self:scanTelepositionFocuses()
    if not ok then return err end
    return #self.telepositionFocuses.." focuses, "..self.blocked.." area locked, "..self.hidden.." without tag data"
  end)
  if fs.exists(journal) then lines[#lines+1] = "Pending transfer. Inspect the pad and use Recover." end
  return lines
end

-- Save identity before moving anything. Reading back catches buffered write failures.
local function readPending()
  local file = assert(io.open(journal, "rb"))
  local data = file:read("*a")
  file:close()
  return data
end

local function remember(self, focus)
  local data = ser.serialize({focus=focus, address=self.tp.address, pad=self.teleposerSide, chest=self.storageSide,
    redstone=self.rs.address, output=self.redstoneSide})
  local file = assert(io.open(journal, "wb"))
  local ok, reason = file:write(data)
  file:close()
  check(ok and readPending() == data, reason or "Could not save pending transfer")
end

local function forget()
  if fs.exists(journal) then assert(fs.remove(journal)) end
end

local function returnFocus(self, f)
  local stack = self:station()
  check(matches(f, stack), "Focus identity changed. Inspect pad manually")
  check(not readSlot(self.tp, self.storageSide, f.slot), "Storage slot "..f.slot.." occupied")
  local moved, reason = self.tp.transferItem(self.teleposerSide, self.storageSide, 1, 1, f.slot)
  check(moved == 1, reason or "Return blocked at slot "..f.slot)
  check(not self:station() and matches(f, readSlot(self.tp, self.storageSide, f.slot)), "Return could not be verified")
end

function controller:recover()
  self.locked = true
  local ok, err = pcall(function()
    self:connect()
    self:resetOutput()
    local stack = self:station()
    if stack then
      check(fs.exists(journal), "Unknown item. Empty the teleposer manually")
      local pending = ser.unserialize(readPending())
      check(pending and pending.address == self.tp.address and pending.pad == self.teleposerSide
        and pending.chest == self.storageSide and pending.redstone == self.rs.address
        and pending.output == self.redstoneSide, "Station changed. Recover manually")
      local f = pending.focus
      check(f and f.tag and tiers[f.itemName], "No saved tag. Return the focus manually")
      returnFocus(self, f)
    end
    forget()
    self.locked = false
  end)
  if not ok then return false, "Locked", tostring(err) end
  local scanned, reason = self:scanTelepositionFocuses()
  if not scanned then return false, "Scan failed", reason end
  return true, "Output low, teleposer clear", "Storage refreshed"
end

-- Startup never moves items. Only an explicit Recover may finish an interrupted return.
function controller:start()
  self:connect()
  local ready, reason = pcall(function()
    self:resetOutput()
    check(not self:station(), "Teleposer occupied. Inspect it and use Recover")
    check(not fs.exists(journal), "Interrupted transfer. Check the pad and use Recover")
  end)
  self.locked = not ready
  local ok, scanError = self:scanTelepositionFocuses()
  if not ready then return false, "Station locked", tostring(reason) end
  if not ok then return false, "Scan failed", scanError end
  return true, "Touch a destination to teleport", ""
end

function controller:teleport(index)
  local f = self.telepositionFocuses[index]
  if self.locked or fs.exists(journal) then
    self.locked = true
    return false, "Locked", "Inspect the station and use Recover"
  end
  if self.stale or not f then return false, "No pulse", "Scan storage and select a destination" end
  if f.duplicate and not f.tag then return false, "No pulse", "Rename duplicate focuses or enable item tags" end
  if f.blocked then return false, "Area focus disabled", "Check clearance before enabling area focuses" end
  local inserted, attempted, sent, stationOK = false,false,false,false
  local ok, reason = pcall(function()
    self:resetOutput()
    check(not self:station(), "Teleposer occupied")
    stationOK = true
    check(matches(f, readSlot(self.tp, self.storageSide, f.slot)), "Storage changed. Scan again")
    remember(self, f)
    local moved, why = self.tp.transferItem(self.storageSide, self.teleposerSide, 1, f.slot, 1)
    if moved == 0 and not self:station() then forget() end
    check(moved == 1, why or "Insertion failed")
    inserted = true
    check(matches(f, self:station()), "Inserted focus differs. Check pad manually")
    attempted = true
    self.rs.setOutput(self.redstoneSide, 15)
    check(self.rs.getOutput(self.redstoneSide) == 15, "High output unverified")
    sent = true
    os.sleep(0.2)
  end)
  local low, resetError = pcall(self.resetOutput, self)
  local returned, returnError = true, nil
  if inserted and low then
    returned, returnError = pcall(returnFocus, self, f)
    if returned then returned, returnError = pcall(forget) end
  end
  self.locked = not stationOK or not low or not returned or fs.exists(journal)
  if ok and low and returned and not self.locked then
    return true, "Pulse sent, focus returned", f.name .. "  /  Arrival and LP are not monitored"
  end
  self.stale = true
  local phase = sent and "Pulse sent" or attempted and "Pulse uncertain" or "No pulse"
  local messages = {}
  if not low then
    phase = "OUTPUT MAY BE HIGH  /  "..phase
    if inserted then phase = phase.."  /  Focus left in pad" end
    messages[#messages+1] = tostring(resetError)
  end
  if not returned then
    phase = phase.."  /  Return unverified"
    messages[#messages+1] = tostring(returnError)
  end
  if not ok then messages[#messages+1] = tostring(reason) end
  if self.locked then phase = phase.."  /  Locked" end
  return false, phase, table.concat(messages,"  /  ")
end

return controller
