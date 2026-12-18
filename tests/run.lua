-- Run from the repository root with Lua 5.2 or newer: lua tests/run.lua
local tests = 0
local function check(value, message)
  assert(value, message)
  tests = tests + 1
end
local focus = {name = "AWWayofTime:telepositionFocus", label = "Home", size = 1, damage = 0}
local source, target, output, moves, failInsert, failReturn, failPulse, failSleep
local actions = {}
package.preload.component = function()
  return {
    isAvailable = function() return true end,
    transposer = {
      getAllStacks = function() return {getAll = function()
        return {[0] = focus, [5] = {}, [8] = {name = 'minecraft:stone', size = 64}, [26] = focus}
      end} end,
      getStackInSlot = function(side) if side == 1 then return source else return target end end,
      getInventorySize = function() return 1 end,
      transferItem = function(from, to, count, fromSlot, toSlot)
        moves = moves + 1
        if from == 1 then
          check(fromSlot == 1 and toSlot == 1, 'Incorrect insert slots')
          if failInsert then return 0 end
          target = source; source = nil
        else
          check(output == 0, 'Returned focus while signal was high')
          if failReturn then return 0 end
          source = target; target = nil
        end
        return 1
      end
    },
    redstone = {setOutput = function(_, level)
      actions[#actions + 1] = level
      output = level
      if level == 15 and failPulse then error('redstone error') end
    end}
  }
end
os.sleep = function(seconds)
  check(seconds >= 0.1 and output == 15 and target ~= nil, 'No focus during pulse')
  if failSleep then error('interrupted pulse') end
end
local controller = require('src.teleposer'):new(5, 1, 5)
controller:scanTelepositionFocuses()
check(#controller.telepositionFocuses == 2, 'Non-focus items were included')
check(controller.telepositionFocuses[1].slot == 1 and controller.telepositionFocuses[2].slot == 27, 'Sparse slots lost')
local function reset()
  source, target, output, moves = focus, nil, 0, 0
  failInsert, failReturn, failPulse, failSleep = false, false, false, false
  actions = {}
end
reset()
check(controller:teleport(1), 'Valid teleport failed')
check(source == focus and target == nil and output == 0 and moves == 2, 'Focus was not returned')
for _, index in ipairs({0, -1, 1.5, 99, '1'}) do
  reset(); check(not controller:teleport(index) and moves == 0, 'Accepted invalid index')
end
reset(); failInsert = true
check(not controller:teleport(1) and output == 0 and #actions == 2, 'Pulsed after failed insertion')
reset(); target = focus
check(not controller:teleport(1) and moves == 0, 'Used occupied teleposer')
reset(); source = {name = focus.name, label = 'Different destination', size = 1, damage = 0}
check(not controller:teleport(1) and moves == 0, 'Used stale selection')
reset(); failReturn = true
check(not controller:teleport(1) and target == focus and output == 0, 'Lost return failure')
check(not controller:teleport(1), 'Allowed retry with stranded focus')
reset(); failPulse = true
check(not controller:teleport(1) and output == 0 and source == focus, 'Pulse error did not clean up')
reset(); failSleep = true
check(not controller:teleport(1) and output == 0 and source == focus, 'Sleep error did not clean up')
package.preload.filesystem = function() return {} end
package.preload.event = function() return {} end
local logger = require('lib.logger-lib'):new('Test', 0, {})
logger.getTime = function() return 'now' end
check(logger:formatMessage('{Message}', 'warning', '100% %1 done') == '100% %1 done', 'Percent characters broke logging')
print(tests .. ' assertions passed')

-- Exercise the real menu loop with a fake terminal and controller.
local rows, screens, iteration = {}, {}, 0
local fake = {telepositionFocuses = {}}
for i = 1, 10 do fake.telepositionFocuses[i] = {name = 'Destination ' .. i} end
function fake:scanTelepositionFocuses() self.telepositionFocuses = {} end
local console = {}
function console:getResolution() return 80, 12 end
function console:clear() rows = {} end
function console:writeLine(line) rows[#rows + 1] = line end
function console:createReader() return {conditions = {}} end
function console:createCondition() return {} end
function console:read(reader)
  iteration = iteration + 1
  screens[iteration] = table.concat(rows, '\n')
  check(not reader.conditions.index.condition(1.5), 'Menu accepted fraction')
  if iteration == 1 then
    check(screens[1]:find('p1%-p2') ~= nil, 'Exact page multiple produced extra page')
    reader.conditions.page.callback('p2')
  elseif iteration == 2 then
    check(screens[2]:find('[6] Destination 6', 1, true) ~= nil, 'Second page missing')
    reader.conditions.scan.callback('s')
  else
    check(screens[3]:find('[0-0]', 1, true) ~= nil, 'Empty rescan left invalid page')
    error('MENU_TEST_DONE')
  end
end
package.loaded.config = nil
package.preload.config = function() return {teleposer = fake, touchInterface = false} end
package.loaded['lib.console-lib'] = {new = function() return console end}
package.loaded['lib.program-lib'] = {new = function()
  return {
    registerShutdown = function() end, registerLogo = function() end, registerInit = function() end,
    registerThread = function(self, callback) self.loop = callback end,
    start = function(self) self.loop() end
  }
end}
local ok, err = pcall(dofile, 'main.lua')
check(not ok and tostring(err):find('MENU_TEST_DONE', 1, true) ~= nil, 'Menu crashed unexpectedly: ' .. tostring(err))
print(tests .. ' total assertions passed, including menu regression checks')

dofile("tests/touch-ui.lua")

-- Verify main.lua selects touch mode for existing configs and wires cleanup.
local started, initialized, closed, resetOutput = false, false, false, false
package.loaded.config = nil
package.preload.config = function()
  return {teleposer = {
    resetOutput = function() resetOutput = true end,
    scanTelepositionFocuses = function() end
  }}
end
package.loaded['src.touch-ui'] = {new = function()
  return {init = function() initialized = true end,
    run = function() started = true end, close = function() closed = true end}
end}
package.loaded['lib.program-lib'] = {new = function()
  return {
    registerShutdown = function(self, callback) self.shutdown = callback end,
    registerLogo = function() end,
    registerInit = function(self, callback) self.init = callback end,
    registerThread = function(self, callback) self.loop = callback end,
    start = function(self) self.init(); self.loop(); self.shutdown() end
  }
end}
dofile('main.lua')
check(initialized and started, 'Main did not default to touchscreen mode')
check(closed and resetOutput, 'Main did not wire touch and redstone cleanup')
print('Main touchscreen startup and cleanup checks passed')
dofile("tests/installer.lua")
