-- Runs headless while a game plays: tells the server's /rpc hub every ~25 s that the play
-- session is still going (GameKeepAliveAsync), as the official launcher does every 30 s.
-- Without it the server ends sessions after 2 minutes. The port script kills it when the
-- game exits.

local json = require("json")
local api = require("api")
local signalr = require("signalr")
local socket = require("socket")

return function(gamedir)
    io.stdout:setvbuf("line")
    local f = io.open(gamedir .. "/conf/state.json", "r")
    local state = f and json.decode(f:read("*a")) or {}
    if f then f:close() end
    local game = state.pending and state.pending.id
    if not (game and state.server and state.token) then
        print("keepalive: nothing to do")
        return
    end
    local client = api.new(state.server, state.token)
    while true do
        local hub, err = signalr.connect(client, "/rpc")
        if not hub and client:refresh() then hub, err = signalr.connect(client, "/rpc") end
        if hub then
            print("keepalive: connected")
            while true do
                local ok, serr = hub:invoke("GameKeepAliveAsync", game)
                if not ok then print("keepalive: " .. tostring(serr)) break end
                -- the poll returns early when the server sends something, so pace the sends
                local t0 = socket.gettime()
                repeat
                    local msgs = hub:poll(25 - (socket.gettime() - t0))
                    if not msgs or hub.closed then break end
                until socket.gettime() - t0 >= 24
                if hub.closed then break end
            end
        else
            print("keepalive: " .. tostring(err))
        end
        socket.sleep(15)
    end
end
