-- Minimal JSON encode/decode for the LANCommander API (UTF-8 passthrough).
-- null decodes to json.null so arrays keep their length; encode(json.null) gives null.

local json = {}
json.null = setmetatable({}, { __tostring = function() return "null" end })

local escapes = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f",
                  ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }

local function encode_string(s)
    return '"' .. s:gsub('[%c"\\]', function(c)
        return escapes[c] or string.format("\\u%04x", c:byte())
    end) .. '"'
end

local function is_array(t)
    local n = 0
    for k in pairs(t) do
        if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end
        n = n + 1
    end
    return n == #t
end

local function encode(v)
    local t = type(v)
    if v == nil or v == json.null then return "null"
    elseif t == "boolean" then return tostring(v)
    elseif t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        if v % 1 == 0 and math.abs(v) < 2^53 then return string.format("%d", v) end
        return string.format("%.14g", v)
    elseif t == "string" then return encode_string(v)
    elseif t == "table" then
        local out = {}
        if next(v) ~= nil and is_array(v) then
            for i = 1, #v do out[i] = encode(v[i]) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        for k, val in pairs(v) do
            out[#out + 1] = encode_string(tostring(k)) .. ":" .. encode(val)
        end
        return "{" .. table.concat(out, ",") .. "}"
    end
    error("cannot encode " .. t)
end
json.encode = encode

local function utf8_char(cp)
    if cp < 0x80 then return string.char(cp)
    elseif cp < 0x800 then
        return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
    elseif cp < 0x10000 then
        return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
    end
    return string.char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40,
                       0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

function json.decode(s)
    local pos = 1

    local function fail(msg) error(("json: %s at %d"):format(msg, pos), 0) end
    local function ws() pos = s:find("[^ \t\r\n]", pos) or #s + 1 end

    local value

    local function str()
        pos = pos + 1
        local parts = {}
        while true do
            local a, b = s:find('[\\"]', pos)
            if not a then fail("unterminated string") end
            parts[#parts + 1] = s:sub(pos, a - 1)
            if s:sub(a, a) == '"' then pos = a + 1; break end
            local c = s:sub(a + 1, a + 1)
            if c == "u" then
                local cp = tonumber(s:sub(a + 2, a + 5), 16) or fail("bad \\u escape")
                pos = a + 6
                if cp >= 0xD800 and cp <= 0xDBFF and s:sub(pos, pos + 1) == "\\u" then
                    local lo = tonumber(s:sub(pos + 2, pos + 5), 16)
                    if lo and lo >= 0xDC00 and lo <= 0xDFFF then
                        cp = 0x10000 + (cp - 0xD800) * 0x400 + (lo - 0xDC00)
                        pos = pos + 6
                    end
                end
                parts[#parts + 1] = utf8_char(cp)
            else
                local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
                parts[#parts + 1] = map[c] or c
                pos = a + 2
            end
        end
        return table.concat(parts)
    end

    function value()
        ws()
        local c = s:sub(pos, pos)
        if c == "{" then
            pos = pos + 1
            local obj = {}
            ws()
            if s:sub(pos, pos) == "}" then pos = pos + 1; return obj end
            while true do
                ws()
                if s:sub(pos, pos) ~= '"' then fail("expected key") end
                local k = str()
                ws()
                if s:sub(pos, pos) ~= ":" then fail("expected ':'") end
                pos = pos + 1
                obj[k] = value()
                ws()
                local d = s:sub(pos, pos); pos = pos + 1
                if d == "}" then return obj end
                if d ~= "," then fail("expected ',' or '}'") end
            end
        elseif c == "[" then
            pos = pos + 1
            local arr = {}
            ws()
            if s:sub(pos, pos) == "]" then pos = pos + 1; return arr end
            while true do
                arr[#arr + 1] = value()
                ws()
                local d = s:sub(pos, pos); pos = pos + 1
                if d == "]" then return arr end
                if d ~= "," then fail("expected ',' or ']'") end
            end
        elseif c == '"' then
            return str()
        elseif s:sub(pos, pos + 3) == "true" then pos = pos + 4; return true
        elseif s:sub(pos, pos + 4) == "false" then pos = pos + 5; return false
        elseif s:sub(pos, pos + 3) == "null" then pos = pos + 4; return json.null
        end
        local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
        if not num or num == "" then fail("unexpected character") end
        pos = pos + #num
        return tonumber(num)
    end

    local ok, res = pcall(value)
    if not ok then return nil, res end
    ws()
    if pos <= #s then return nil, "json: trailing data at " .. pos end
    return res
end

-- Treat json.null as nil when reading fields
function json.v(x) if x == json.null then return nil end return x end

return json
