local component = require("component")
local teleposer = {}
local focusNames = {
  ["AWWayofTime:telepositionFocus"] = true,
  ["AWWayofTime:enhancedTelepositionFocus"] = true,
  ["AWWayofTime:reinforcedTelepositionFocus"] = true,
  ["AWWayofTime:demonicTelepositionFocus"] = true
}
local function isFocus(stack)
  return stack and (stack.size or 0) > 0 and focusNames[stack.name] == true
end
function teleposer:newFormConfig(config)
  return self:new(config.teleposerSide, config.storageSide, config.redstoneSide)
end
function teleposer:new(teleposerSide, storageSide, redstoneSide)
  assert(teleposerSide ~= nil and storageSide ~= nil and redstoneSide ~= nil, "Missing component side")
  for _, side in ipairs({teleposerSide, storageSide, redstoneSide}) do
    assert(type(side) == "number" and side % 1 == 0 and side >= 0 and side <= 5,
      "Component sides must be integers from 0 to 5")
  end
  assert(teleposerSide ~= storageSide, "Storage and teleposer sides must differ")
  assert(component.isAvailable("transposer"), "A transposer is required")
  assert(component.isAvailable("redstone"), "A redstone I/O component is required")
  local obj = {
    transposerProxy = component.transposer, redstoneProxy = component.redstone,
    teleposerSide = teleposerSide, storageSide = storageSide, redstoneSide = redstoneSide,
    telepositionFocuses = {}
  }
  function obj:resetOutput()
    self.redstoneProxy.setOutput(self.redstoneSide, 0)
  end
  function obj:scanTelepositionFocuses()
    local stacks = assert(self.transposerProxy.getAllStacks(self.storageSide), "Storage inventory is unavailable").getAll()
    local focuses = {}
    -- getAll uses zero-based keys; transferItem uses one-based slots.
    for slot, stack in pairs(stacks) do
      if type(slot) == "number" and isFocus(stack) then
        focuses[#focuses + 1] = {name = stack.label, slot = slot + 1,
          itemName = stack.name, damage = stack.damage}
      end
    end
    table.sort(focuses, function(a, b) return a.slot < b.slot end)
    self.telepositionFocuses = focuses
  end
  function obj:teleport(index)
    if type(index) ~= "number" or index % 1 ~= 0 or not self.telepositionFocuses[index] then
      return false, "Invalid focus index"
    end
    local focus = self.telepositionFocuses[index]
    local inserted = false
    local ok, err = pcall(function()
      self:resetOutput()
      local current = self.transposerProxy.getStackInSlot(self.storageSide, focus.slot)
      assert(isFocus(current) and current.name == focus.itemName and current.label == focus.name
        and current.damage == focus.damage, "Storage changed; scan again before teleporting")
      assert(self.transposerProxy.getInventorySize(self.teleposerSide), "Teleposer inventory is unavailable")
      local occupied = self.transposerProxy.getStackInSlot(self.teleposerSide, 1)
      assert(not occupied or (occupied.size or 0) == 0, "Teleposer already contains an item; remove it first")
      assert(self.transposerProxy.transferItem(self.storageSide, self.teleposerSide, 1, focus.slot, 1) == 1,
        "Could not insert focus; teleport cancelled")
      inserted = true
      self.redstoneProxy.setOutput(self.redstoneSide, 15)
      os.sleep(0.2)
    end)
    local resetOK, resetError = pcall(function() self:resetOutput() end)
    if inserted then
      local returned, count = pcall(self.transposerProxy.transferItem,
        self.teleposerSide, self.storageSide, 1, 1, focus.slot)
      if not returned or count ~= 1 then
        return false, "Focus could not be returned; inspect the teleposer before retrying"
      end
    end
    if not resetOK then return false, "Could not reset redstone: " .. tostring(resetError) end
    if not ok then return false, tostring(err) end
    return true
  end
  return setmetatable(obj, {__index = self})
end
return teleposer
