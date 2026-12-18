-- Approximate OpenComputers cell widths for the test labels.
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
return unicode
