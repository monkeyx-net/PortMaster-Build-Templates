-- Writes uncompressed (stored) zip archives, as LANCommander packs saves.
-- CFWs have unzip but not always zip, so saves are packed here.

local bit = require("bit")

local crc_table = {}
for i = 0, 255 do
    local c = i
    for _ = 1, 8 do
        if bit.band(c, 1) == 1 then c = bit.bxor(0xEDB88320, bit.rshift(c, 1)) else c = bit.rshift(c, 1) end
    end
    crc_table[i] = c
end

local function crc32(data)
    local c = 0xFFFFFFFF
    for i = 1, #data do
        c = bit.bxor(crc_table[bit.band(bit.bxor(c, data:byte(i)), 0xFF)], bit.rshift(c, 8))
    end
    return bit.bxor(c, 0xFFFFFFFF) % 2^32
end

local function u16(n) return string.char(n % 256, math.floor(n / 256) % 256) end
local function u32(n)
    return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256)
end

local zip = {}
zip.__index = zip
zip.crc32 = crc32

function zip.create(path)
    local f, err = io.open(path, "wb")
    if not f then return nil, err end
    return setmetatable({ f = f, offset = 0, entries = {} }, zip)
end

-- name: archive path with / separators; data: file contents
function zip:add(name, data)
    local crc = crc32(data)
    -- general purpose flag bit 11: names are UTF-8; DOS time 1980-01-01 00:00
    local header = "PK\3\4" .. u16(20) .. u16(0x0800) .. u16(0) .. u16(0) .. u16(0x21)
        .. u32(crc) .. u32(#data) .. u32(#data) .. u16(#name) .. u16(0) .. name
    self.f:write(header, data)
    self.entries[#self.entries + 1] = { name = name, crc = crc, size = #data, offset = self.offset }
    self.offset = self.offset + #header + #data
end

function zip:close()
    local start = self.offset
    local size = 0
    for _, e in ipairs(self.entries) do
        local cd = "PK\1\2" .. u16(20) .. u16(20) .. u16(0x0800) .. u16(0) .. u16(0) .. u16(0x21)
            .. u32(e.crc) .. u32(e.size) .. u32(e.size) .. u16(#e.name) .. u16(0) .. u16(0)
            .. u16(0) .. u16(0) .. u32(0) .. u32(e.offset) .. e.name
        self.f:write(cd)
        size = size + #cd
    end
    self.f:write("PK\5\6" .. u16(0) .. u16(0) .. u16(#self.entries) .. u16(#self.entries)
        .. u32(size) .. u32(start) .. u16(0))
    self.f:close()
end

return zip
