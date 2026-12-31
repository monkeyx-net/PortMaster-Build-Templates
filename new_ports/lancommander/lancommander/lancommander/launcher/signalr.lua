-- Minimal SignalR client (JSON protocol, long-polling transport) for the LANCommander
-- /rpc hub. Only sends: keep-alives for the game being played, plus pings.

local http = require("socket.http")
local ltn12 = require("ltn12")
local json = require("json")

local RS = "\30" -- SignalR record separator

local hub = {}
hub.__index = hub

-- api: an api.lua client (base url + token)
function hub.connect(api, path)
    local self = setmetatable({ api = api, path = path or "/rpc" }, hub)
    local status, res = api:request("POST", self.path .. "/negotiate?negotiateVersion=1", "")
    if status ~= 200 or type(res) ~= "table" then
        return nil, "negotiate failed (HTTP " .. tostring(status) .. ")"
    end
    self.token = json.v(res.connectionToken) or json.v(res.connectionId)
    if not self.token then return nil, "negotiate: no connection token" end
    local ok, err = self:send({ protocol = "json", version = 1 })
    if not ok then return nil, err end
    -- the handshake response comes back on the first poll
    local msgs, perr = self:poll(5)
    if not msgs then return nil, "handshake: " .. tostring(perr) end
    for _, m in ipairs(msgs) do
        if m.error then return nil, "handshake: " .. tostring(m.error) end
    end
    return self
end

function hub:url()
    return self.api.base .. self.path .. "?id=" .. require("api").urlencode(self.token)
end

function hub:send(msg)
    local data = json.encode(msg) .. RS
    local ok, status = http.request({
        url = self:url(), method = "POST",
        headers = self.api:headers({ ["content-type"] = "text/plain;charset=UTF-8",
                                     ["content-length"] = tostring(#data) }),
        source = ltn12.source.string(data), sink = ltn12.sink.null(),
    })
    if not ok then return nil, status end
    if status ~= 200 then return nil, "send: HTTP " .. tostring(status) end
    return true
end

-- Wait up to `timeout` seconds for messages. Returns a list (maybe empty), or nil when the
-- server closed the connection.
function hub:poll(timeout)
    local out = {}
    local old = http.TIMEOUT
    http.TIMEOUT = timeout or 10
    local ok, status = http.request({
        url = self:url(), method = "GET", headers = self.api:headers({ accept = "*/*" }),
        sink = ltn12.sink.table(out),
    })
    http.TIMEOUT = old
    if not ok then
        if status == "timeout" then return {} end -- no messages yet; poll again
        return nil, status
    end
    if status == 204 then return nil, "closed by server" end
    if status ~= 200 then return nil, "poll: HTTP " .. tostring(status) end
    local msgs = {}
    for record in table.concat(out):gmatch("([^" .. RS .. "]+)" .. RS) do
        local m = json.decode(record)
        if type(m) == "table" then
            msgs[#msgs + 1] = m
            if m.type == 7 then self.closed = true end -- Close message
        end
    end
    return msgs
end

-- Fire-and-forget hub method call (no invocationId)
function hub:invoke(target, ...)
    return self:send({ type = 1, target = target, arguments = { ... } })
end

function hub:ping() return self:send({ type = 6 }) end

function hub:close()
    pcall(function() self:send({ type = 7 }) end)
    http.request({ url = self:url(), method = "DELETE", headers = self.api:headers() })
end

return hub
