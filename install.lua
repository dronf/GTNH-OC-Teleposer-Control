-- OpenOS installer for dronf/GTNH-OC-Teleposer-Control.
-- Download and validate everything before replacing installed files.
local fs = require("filesystem")
local computer = require("computer")
local base = "https://raw.githubusercontent.com/dronf/GTNH-OC-Teleposer-Control/main/"
local target = "/home/"
local files = {
  "main.lua", "config.lua", "version.lua", "src/teleposer.lua", "src/touch-ui.lua",
  "lib/program-lib.lua", "lib/console-lib.lua", "lib/logger-lib.lua",
  "lib/logger-handler/file-logger-handler-lib.lua",
  "lib/logger-handler/discord-logger-handler-lib.lua", "LICENSE"
}
local wget = assert(loadfile("/bin/wget.lua"), "OpenOS wget is required")
local stage = target .. ".teleposer-install-" .. math.floor(computer.uptime() * 1000)
while fs.exists(stage) do stage = stage .. "-new" end
assert(fs.makeDirectory(stage))
local changes = {}
local preservedConfig = fs.exists(target .. "config.lua")
local function parent(path)
  local dir = fs.path(path)
  if not fs.exists(dir) then assert(fs.makeDirectory(dir)) end
end

local ok, err = pcall(function()
  print("Downloading Teleposer Control from dronf/main...")
  for _, name in ipairs(files) do
    local path = stage .. "/new/" .. name
    parent(path)
    local downloaded, reason = wget("-f", base .. name, path)
    assert(downloaded, "Download failed for " .. name .. ": " .. tostring(reason))
    assert(fs.size(path) > 0, "Empty download: " .. name)
    if name:match("%.lua$") then
      local chunk, syntaxError = loadfile(path)
      assert(chunk, "Invalid Lua in " .. name .. ": " .. tostring(syntaxError))
    end
  end
  for _, name in ipairs(files) do
    if name ~= "config.lua" or not preservedConfig then
      local path = target .. name
      assert(not fs.isDirectory(path), "Expected a file: " .. path)
      parent(path)
      local change = {path = path}
      changes[#changes + 1] = change
      if fs.exists(path) then
        local backup = stage .. "/backup/" .. name
        parent(backup)
        assert(fs.rename(path, backup))
        change.backup = backup
      end
      assert(fs.rename(stage .. "/new/" .. name, path))
      change.installed = true
    end
  end
end)

if not ok then
  local rollbackErrors = {}
  for i = #changes, 1, -1 do
    local change = changes[i]
    local restored, reason = pcall(function()
      if change.installed then assert(fs.remove(change.path)) end
      if change.backup then assert(fs.rename(change.backup, change.path)) end
    end)
    if not restored then rollbackErrors[#rollbackErrors + 1] = tostring(reason) end
  end
  if #rollbackErrors == 0 then
    fs.remove(stage)
  else
    io.stderr:write("Some files could not be restored. Backups remain in " .. stage .. "\n"
      .. table.concat(rollbackErrors, "\n") .. "\n")
  end
  error("Installation failed: " .. tostring(err), 0)
end

local removed = fs.remove(stage)
if not removed then print("Installed; temporary files could not be removed: " .. stage) end
print("Teleposer Control installed in /home.")
if preservedConfig then
  print("Existing config.lua preserved. Ensure enableAutoUpdate = false.")
  print("Touch mode defaults on; set touchInterface = false for the text menu.")
else
  print("Edit /home/config.lua and set the three component sides before starting.")
end
print("From /home, run: main")
print("Stop the program before running this installer again to update.")
