local sides = require("sides")

local loggerLib = require("lib.logger-lib")
local discordLoggerHandler = require("lib.logger-handler.discord-logger-handler-lib")
local fileLoggerHandler = require("lib.logger-handler.file-logger-handler-lib")

local teleposer = require("src.teleposer")

local config = {
  refreshSeconds = 5, -- Use 0 for manual scans only
  touchInterface = true,
  allowAreaFocuses = false, -- Larger focuses can move nearby equipment
  favorites = {}, -- Ordered anvil names, e.g. {"Home", "Factory"}
  categories = {}, -- e.g. {["Factory"]="Industry", ["Moon"]="Space"}
  colors = {Industry=0x276750, Space=0x554582, Outpost=0x854E2A},

  logger = loggerLib:newFormConfig({
    name = "Teleposer Control",
    timeZone = 3, -- Your time zone
    handlers = {
      discordLoggerHandler:newFormConfig({
        logLevel = "warning",
        messageFormat = "{Time:%d.%m.%Y %H:%M:%S} [{LogLevel}]: {Message}",
        discordWebhookUrl = "" -- Discord Webhook URL
      }),
      fileLoggerHandler:newFormConfig({
        logLevel = "info",
        messageFormat = "{Time:%d.%m.%Y %H:%M:%S} [{LogLevel}]: {Message}",
        filePath = "logs.log"
      })
    }
  }),

  teleposer = teleposer:newFormConfig({
    teleposerSide = sides.east, -- Side of the transposer facing the teleposer
    storageSide = sides.north, -- Side of the transposer facing the storage chest
    redstoneSide = sides.up -- Side of the Redstone I/O facing the teleposer
  })
}

return config