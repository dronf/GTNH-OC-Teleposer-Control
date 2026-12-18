local component = require("component")
local event = require("event")
local computer = require("computer")
local unicode = require("unicode")

local ui = {}
local function text(value, width)
  local s = tostring(value or ""):gsub("[%c]", " ")
  if unicode.wlen(s) <= width then return s end
  local result = ""
  for i = 1, unicode.len(s) do
    local char = unicode.sub(s, i, i)
    if unicode.wlen(result .. char) > width - 3 then break end
    result = result .. char
  end
  return result .. "..."
end

function ui:new(controller, logger)
  local obj = {controller = controller, logger = logger, gpu = component.gpu,
    page = 1, buttons = {}, status = "Touch a destination to teleport", detail = "",
    busy = false, readyAt = 0}
  return setmetatable(obj, {__index = self})
end

function ui:init()
  local w, h = self.gpu.maxResolution()
  assert(w >= 100 and h >= 50, "Touch interface requires a Tier 3 GPU and screen; set touchInterface = false for text mode")
  self.screenAddress = assert(self.gpu.getScreen(), "GPU is not bound to a screen")
  self.screen = component.proxy(self.screenAddress)
  self.wasPrecise = self.screen.isPrecise()
  self.screen.setPrecise(false)
  self.gpu.setResolution(100, 50)
end

function ui:close()
  if self.screen and self.wasPrecise ~= nil then self.screen.setPrecise(self.wasPrecise) end
end

function ui:pageCount()
  return math.max(1, math.ceil(#self.controller.telepositionFocuses / 24))
end

function ui:button(x, y, width, height, label, action, index, enabled)
  local active = enabled and not self.busy
  self.gpu.setBackground(active and 0x245A78 or 0x252C34)
  self.gpu.setForeground(active and 0xFFFFFF or 0x89939E)
  self.gpu.fill(x, y, width, height, " ")
  label = text(label, width - 2)
  self.gpu.set(x + math.floor((width - unicode.wlen(label)) / 2), y + math.floor(height / 2), label)
  if active then
    self.buttons[#self.buttons + 1] = {x = x, y = y, width = width, height = height,
      action = action, index = index}
  end
end

function ui:line(y, label, color)
  self.gpu.setBackground(0x101820)
  self.gpu.setForeground(color or 0xFFFFFF)
  self.gpu.set(3, y, text(label, 96))
end

function ui:draw()
  self.page = math.max(1, math.min(self.page, self:pageCount()))
  self.buttons = {}
  self.gpu.setBackground(0x101820)
  self.gpu.setForeground(0xFFFFFF)
  self.gpu.fill(1, 1, 100, 50, " ")
  self:line(2, "TELEPOSER CONTROL")
  self:line(3, #self.controller.telepositionFocuses .. " destinations  |  Page " .. self.page .. " / " .. self:pageCount())
  for cell = 1, 24 do
    local index = (self.page - 1) * 24 + cell
    local focus = self.controller.telepositionFocuses[index]
    self:button(3 + ((cell - 1) % 4) * 24, 5 + math.floor((cell - 1) / 4) * 6,
      22, 5, focus and (index .. ". " .. focus.name) or "-", "teleport", index, focus ~= nil)
  end
  if #self.controller.telepositionFocuses == 0 then
    self:line(41, "No focuses found. Put named focuses in storage and press Scan.")
  end
  self:line(42, self.status, self.failed and 0xFFAA88 or 0x8FE3C1)
  self:line(43, self.detail)
  self:button(3, 46, 22, 3, "< Previous", "previous", nil, self.page > 1)
  self:button(27, 46, 22, 3, "Scan storage", "scan", nil, true)
  self:button(51, 46, 22, 3, "Quit", "quit", nil, true)
  self:button(75, 46, 22, 3, "Next >", "next", nil, self.page < self:pageCount())
  self:line(50, "One tap activates a destination  |  S: scan  |  Left/Right: page  |  Q: quit", 0xAAB8C5)
end

function ui:activate(action, index)
  if self.busy then return end
  if action == "previous" then self.page = math.max(1, self.page - 1)
  elseif action == "next" then self.page = math.min(self:pageCount(), self.page + 1)
  elseif action == "quit" then event.push("exit"); return
  elseif action == "scan" or action == "teleport" then
    if computer.uptime() < self.readyAt then return end
    if action == "teleport" and not self.controller.telepositionFocuses[index] then return end
    self.busy = true
    self.failed = false
    self.detail = ""
    self.status = action == "scan" and "Scanning storage..." or "Teleporting..."
    self:draw()
    local ok, result, reason
    if action == "scan" then
      ok, result = pcall(function() self.controller:scanTelepositionFocuses() end)
      self.page = 1
      self.status = ok and "Storage scanned" or "Storage scan failed"
      self.detail = ok and "" or tostring(result)
    else
      local name = self.controller.telepositionFocuses[index].name
      ok, result, reason = pcall(function() return self.controller:teleport(index) end)
      self.status = ok and result and "Pulse sent; focus returned" or "Teleport failed"
      self.detail = name .. " - " .. ((ok and result) and "Arrival and LP are not monitored" or tostring(ok and reason or result))
      ok = ok and result == true
    end
    self.busy = false
    self.failed = not ok
    -- Queued double taps are ignored while the UI recovers after an operation.
    self.readyAt = computer.uptime() + 1
    if not ok and self.logger then self.logger:warning(self.status .. ": " .. self.detail) end
  end
  self:draw()
end

function ui:handle(name, address, x, y, button)
  if name == "touch" and address == self.screenAddress and button == 0 then
    for _, rect in ipairs(self.buttons) do
      if x >= rect.x and x < rect.x + rect.width and y >= rect.y and y < rect.y + rect.height then
        self:activate(rect.action, rect.index)
        return
      end
    end
  elseif name == "key_down" then
    -- key_down's third/fourth fields are character and keyboard scan code.
    if y == 203 then self:activate("previous")
    elseif y == 205 then self:activate("next")
    elseif y == 31 then self:activate("scan") end
  elseif name == "interrupted" then event.push("exit") end
end

function ui:run()
  self:draw()
  while true do self:handle(event.pull()) end
end

return ui
