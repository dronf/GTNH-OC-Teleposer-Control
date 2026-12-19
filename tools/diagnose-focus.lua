-- Read-only comparison of transposer snapshots. Does not move or print item NBT.
local component = require("component")
local shell = require("shell")
local savedPath, savedDir = package.path, shell.getWorkingDirectory()
local home = "/home/teleposer-control"
assert(shell.setWorkingDirectory(home), "Teleposer Control is not installed")
package.path = home .. "/?.lua;" .. package.path
local ok, reason = pcall(function()
  local config = assert(loadfile(home .. "/config.lua"))()
  local side = config.teleposer.storageSide
  local transposer = component.transposer
  local handle, why = transposer.getAllStacks(side)
  assert(handle, why or "Could not access storage")
  local bulk = handle.getAll()
  local keys = {}
  for slot, stack in pairs(bulk) do
    if type(slot) == "number" and type(stack) == "table"
      and type(stack.name) == "string" and stack.name:lower():find("telepositionfocus", 1, true) then
      keys[#keys + 1] = slot
    end
  end
  table.sort(keys)
  print("Storage side: " .. tostring(side) .. ", focuses: " .. #keys)
  for _, slot in ipairs(keys) do
    local bulkStack = bulk[slot]
    local direct, err = transposer.getStackInSlot(side, slot + 1)
    if not direct then
      print("Slot " .. (slot + 1) .. ": direct read failed: " .. tostring(err))
    else
      local differences = {}
      for _, field in ipairs({"name", "label", "size", "damage", "tag"}) do
        if bulkStack[field] ~= direct[field] then
          differences[#differences + 1] = field
        end
      end
      local tag = type(bulkStack.tag) .. "/" .. type(direct.tag)
      print("Slot " .. (slot + 1) .. " " .. tostring(bulkStack.label) .. ": "
        .. (#differences == 0 and "MATCH" or table.concat(differences, ", "))
        .. " (tag types " .. tag .. ")")
    end
  end
end)
package.path = savedPath
shell.setWorkingDirectory(savedDir)
if not ok then error(reason, 0) end
