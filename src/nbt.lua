-- Canonicalize gzipped Minecraft NBT so compound key order and gzip headers
-- do not affect item identity. Unsupported or malformed tags fail closed.
local inflate = require("lib.inflate")
local M = {}
local MAX_NBT = 65536

local function u32le(s, p)
  local a,b,c,d = s:byte(p,p+3)
  assert(d, "truncated gzip footer")
  return a + b*256 + c*65536 + d*16777216
end

function M.canonical(gzip)
  assert(type(gzip) == "string" and #gzip >= 18 and #gzip <= MAX_NBT,
    "invalid or oversized gzip tag")
  assert(gzip:sub(1,3) == "\31\139\8", "invalid gzip header")
  local flags = gzip:byte(4)
  assert(flags < 32, "invalid gzip flags")
  local expected = u32le(gzip,#gzip-3)
  assert(expected <= MAX_NBT, "NBT tag too large")
  local p = 11
  local function skip(n)
    p = p + n
    assert(p <= #gzip-7, "truncated gzip header")
  end
  if bit32.band(flags,4) ~= 0 then
    local a,b = gzip:byte(p,p+1)
    assert(b, "truncated gzip extra header")
    skip(2+a+b*256)
  end
  local function skipString()
    local e = gzip:find("\0",p,true)
    assert(e and e < #gzip-7, "truncated gzip string")
    p = e + 1
  end
  if bit32.band(flags,8) ~= 0 then skipString() end
  if bit32.band(flags,16) ~= 0 then skipString() end
  if bit32.band(flags,2) ~= 0 then skip(2) end
  -- A gzip stream contains raw DEFLATE beginning at this one-based offset.
  local data = inflate.newRaw(gzip, MAX_NBT):inflate(p, u32le(gzip,#gzip-7))
  assert(#data == expected, "gzip length mismatch")
  local i, entries = 1, 0
  local function take(n)
    assert(n >= 0 and i+n-1 <= #data, "truncated NBT")
    local value = data:sub(i,i+n-1)
    i = i+n
    return value
  end
  local function number(n)
    local bytes = take(n)
    local value = 0
    for j=1,n do value = value*256 + bytes:byte(j) end
    return value
  end
  local function str()
    return take(number(2))
  end
  local function part(s)
    return tostring(#s)..":"..s
  end
  local read
  read = function(kind,depth)
    assert(depth <= 32, "NBT nesting too deep")
    entries = entries + 1
    assert(entries <= 8192, "too many NBT entries")
    if kind == 1 then return take(1)
    elseif kind == 2 then return take(2)
    elseif kind == 3 or kind == 5 then return take(4)
    elseif kind == 4 or kind == 6 then return take(8)
    elseif kind == 7 then return part(take(number(4)))
    elseif kind == 8 then return part(str())
    elseif kind == 9 then
      local subtype, count = number(1), number(4)
      assert(count <= 8192 and (subtype ~= 0 or count == 0), "invalid NBT list")
      local out = {string.char(subtype), tostring(count), ":"}
      for _=1,count do out[#out+1] = part(read(subtype,depth+1)) end
      return table.concat(out)
    elseif kind == 10 then
      local out, seen = {}, {}
      while true do
        local typ = number(1)
        if typ == 0 then break end
        local name = str()
        assert(not seen[name], "duplicate NBT key")
        seen[name] = true
        out[#out+1] = part(name)..string.char(typ)..part(read(typ,depth+1))
      end
      table.sort(out)
      return table.concat(out)
    elseif kind == 11 then return part(take(number(4)*4))
    else error("unsupported NBT tag "..tostring(kind)) end
  end
  assert(number(1) == 10, "expected NBT compound")
  local root = part(str()) .. read(10,0)
  assert(i == #data+1, "trailing NBT data")
  return root
end

return M
