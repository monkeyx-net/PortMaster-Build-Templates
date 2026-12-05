-- LANCommander server REST API over LuaSocket (plain HTTP: LuaSocket has no TLS).
-- Pure Lua: used from Love2D threads and the headless helper.

local http = require("socket.http")
local ltn12 = require("ltn12")
local json = require("json")

http.TIMEOUT = 30

local api = {}
api.__index = api

function api.new(base, token)
    base = (base or ""):gsub("/+$", "")
    if base ~= "" and not base:match("^%a[%w+.-]*://") then base = "http://" .. base end
    return setmetatable({ base = base, token = token }, api)
end

local function urlencode(s)
    return (tostring(s):gsub("[^%w%-_%.~]", function(c) return string.format("%%%02X", c:byte()) end))
end
api.urlencode = urlencode

function api:headers(extra)
    local h = { ["accept"] = "application/json" }
    if self.token and self.token.accessToken then
        h["authorization"] = "Bearer " .. self.token.accessToken
    end
    for k, v in pairs(extra or {}) do h[k] = v end
    return h
end

-- Returns status, decoded body (or raw string), raw body. status is nil on a network error.
function api:request(method, path, body, opts)
    opts = opts or {}
    local out = {}
    local src, headers
    if body ~= nil then
        local data = type(body) == "string" and body or json.encode(body)
        src = ltn12.source.string(data)
        headers = self:headers({ ["content-type"] = opts.content_type or "application/json",
                                 ["content-length"] = tostring(#data) })
    else
        headers = self:headers()
    end
    local ok, status = http.request({
        url = self.base .. path, method = method, headers = headers,
        source = src, sink = ltn12.sink.table(out), redirect = false,
    })
    if not ok then return nil, status end
    local raw = table.concat(out)
    local decoded = raw
    if raw:match("^%s*[%[{\"]") then
        decoded = json.decode(raw) or raw
    end
    return status, decoded, raw
end

function api:get(path) return self:request("GET", path) end
function api:post(path, body) return self:request("POST", path, body or "") end

-- Stream a GET into a file. progress(done) is called as data arrives.
function api:download(path, file, progress)
    local f, ferr = io.open(file, "wb")
    if not f then return nil, ferr end
    local done = 0
    local sink = function(chunk, err)
        if chunk then
            f:write(chunk)
            done = done + #chunk
            if progress then progress(done) end
        end
        return 1
    end
    local ok, status, resp_headers = http.request({
        url = self.base .. path, method = "GET", headers = self:headers({ accept = "*/*" }),
        sink = sink, redirect = true,
    })
    f:close()
    if not ok then os.remove(file); return nil, status end
    if status ~= 200 then os.remove(file); return nil, "HTTP " .. tostring(status) end
    return true, done, resp_headers
end

-- multipart/form-data upload of one file (field "file"), as the SDK sends saves
function api:upload(path, filename, filepath)
    local f, err = io.open(filepath, "rb")
    if not f then return nil, err end
    local data = f:read("*a")
    f:close()
    local boundary = "----lcboundary" .. tostring(os.time()) .. tostring(math.random(100000, 999999))
    local body = "--" .. boundary .. "\r\n"
        .. 'Content-Disposition: form-data; name="file"; filename="' .. filename .. '"\r\n'
        .. "Content-Type: application/octet-stream\r\n\r\n"
        .. data .. "\r\n--" .. boundary .. "--\r\n"
    return self:request("POST", path, body, { content_type = "multipart/form-data; boundary=" .. boundary })
end

-- Auth -----------------------------------------------------------------------

function api:login(username, password)
    local status, res = self:request("POST", "/api/Auth/Login", { Username = username, Password = password })
    if status == 200 and type(res) == "table" and res.accessToken then
        self.token = res
        return true
    end
    if not status then return nil, "Cannot reach server: " .. tostring(res) end
    local msg = type(res) == "table" and (res.detail or res.title or res.message) or res
    return nil, (msg and msg ~= "" and tostring(msg)) or ("Login failed (HTTP " .. tostring(status) .. ")")
end

function api:refresh()
    if not (self.token and self.token.refreshToken) then return nil, "no token" end
    local status, res = self:request("POST", "/api/Auth/Refresh", self.token)
    if status == 200 and type(res) == "table" and res.accessToken then
        self.token = res
        return true
    end
    return nil, "refresh failed (" .. tostring(status) .. ")"
end

-- GET a JSON resource, renewing the token once on 401
function api:get_json(path)
    local status, res = self:get(path)
    if status == 401 and self:refresh() then status, res = self:get(path) end
    if status == 200 then return res end
    if not status then return nil, "Cannot reach server: " .. tostring(res) end
    return nil, "HTTP " .. tostring(status) .. " for " .. path
end

return api
