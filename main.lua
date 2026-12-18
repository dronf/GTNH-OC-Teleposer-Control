local programLib = require("lib.program-lib")
local consoleLib = require("lib.console-lib")

package.loaded.config = nil
local config = require("config")

local version = require("version")

local repository = "Navatusein/GTNH-OC-Teleposer-Control"
local archiveName = "TeleposerControl"

local program = programLib:new(config.logger, config.enableAutoUpdate, version, repository, archiveName)
local console = consoleLib:new()
local touchUI

local logo = {
  " _____    _                                   ____            _             _ ",
  "|_   _|__| | ___ _ __   ___  ___  ___ _ __   / ___|___  _ __ | |_ _ __ ___ | |",
  "  | |/ _ \\ |/ _ \\ '_ \\ / _ \\/ __|/ _ \\ '__| | |   / _ \\| '_ \\| __| '__/ _ \\| |",
  "  | |  __/ |  __/ |_) | (_) \\__ \\  __/ |    | |__| (_) | | | | |_| | | (_) | |",
  "  |_|\\___|_|\\___| .__/ \\___/|___/\\___|_|     \\____\\___/|_| |_|\\__|_|  \\___/|_|",
  "                |_|  ",
}

local function init()
  config.teleposer:resetOutput()
  config.teleposer:scanTelepositionFocuses()
  if config.touchInterface ~= false then
    touchUI = require("src.touch-ui"):new(config.teleposer, config.logger)
    touchUI:init()
  end
end

local function loop()
  local _, height = console:getResolution()
  local pageSize = math.max(1, height - 7)
  local status = ""
  local page = 0

  while true do
    console:clear()

    local pageCount = math.max(1, math.ceil(#config.teleposer.telepositionFocuses / pageSize))
    page = math.min(page, pageCount - 1)
    local elementsOnPage = math.min(pageSize, #config.teleposer.telepositionFocuses - (page * pageSize))
    local first = math.floor((page * pageSize) + 1)
    local last = math.floor(first + elementsOnPage - 1)

    for i = first, last, 1 do
      console:writeLine("["..i.."] "..config.teleposer.telepositionFocuses[i].name)
    end

    console:writeLine(status)
    console:writeLine("Enter ["..(#config.teleposer.telepositionFocuses ~= 0 and first or 0).."-"..last.."] teleposition focus index")
    console:writeLine("Enter [p1-p"..pageCount.."] to select page")
    console:writeLine("Enter [s] to scan teleposition focuses")

    local reader = console:createReader()

    reader.conditions.index = console:createCondition()
    reader.conditions.index.userInputToNumber = true
    reader.conditions.index.condition = function(userInput)
      return userInput % 1 == 0 and userInput > 0 and userInput <= #config.teleposer.telepositionFocuses and #config.teleposer.telepositionFocuses ~= 0
    end
    reader.conditions.index.callback = function(userInput)
      local ok, err = config.teleposer:teleport(userInput)
      status = ok and "Pulse sent; focus returned" or err
      if not ok then config.logger:warning(err) end
    end

    reader.conditions.page = console:createCondition()
    reader.conditions.page.userInputToLower = true
    reader.conditions.page.condition = function(userInput)
      local page = string.match(userInput, "^p(%d+)$")
      page = tonumber(page)
      return page ~= nil and page > 0 and page <= pageCount
    end
    reader.conditions.page.callback = function(userInput)
      page = string.match(userInput, "^p(%d+)$") - 1
    end

    reader.conditions.scan = console:createCondition()
    reader.conditions.scan.userInputToLower = true
    reader.conditions.scan.condition = function(userInput)
      return userInput == "s"
    end
    reader.conditions.scan.callback = function(userInput)
      config.teleposer:scanTelepositionFocuses()
      page = 0
      status = "Storage scanned"
    end

    console:read(reader)
  end
end

program:registerShutdown(function()
  config.teleposer:resetOutput()
  if touchUI then touchUI:close() end
end)
program:registerLogo(logo)
program:registerInit(init)
program:registerThread(function()
  if touchUI then touchUI:run() else loop() end
end)
program:start()