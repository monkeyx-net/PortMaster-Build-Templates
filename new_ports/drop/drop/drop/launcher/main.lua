-- Drop for PortMaster: front end for drop-pm (server, code sign-in, library)
--
-- usage: love launcher <drop-pm binary> <data dir>
-- drop-pm runs in the background and prints JSON lines, which are polled here.

local json = require("json")
local osk = require("osk")

local VW, VH = 640, 480
local COLS, ROWS = 4, 2
local CELL_W, CELL_H, COVER_W, COVER_H = 150, 180, 120, 150
local GRID_X, GRID_Y = 20, 62

local colors = {
    bg     = { 0.07, 0.07, 0.09 },
    panel  = { 0.12, 0.12, 0.15, 0.97 },
    field  = { 0.05, 0.05, 0.07 },
    key    = { 0.20, 0.20, 0.25 },
    row    = { 0.16, 0.16, 0.20 },
    accent = { 0.15, 0.45, 0.95 },
    text   = { 0.95, 0.95, 0.97 },
    dim    = { 0.60, 0.62, 0.68 },
    warn   = { 1.00, 0.45, 0.40 },
}

local paths = {}
local fonts = {}
local transform = { scale = 1, ox = 0, oy = 0 }
local screen = "busy"
local busyText = "Starting..."
local errorText, retry = nil, nil
local job = nil
local keyboard = nil
local status = {}
local server = { address = "", https = false }
local serverSel = 1
local code = nil
local games, covers = {}, {}
local sel, top = 1, 0
local menuSel = 1
local detailScroll = 0
local refreshing = nil -- progress text while the library updates in the background
local held = { action = nil, t = 0 }
local spin = 0

---------------------------------------------------------------------------
-- drop-pm jobs
---------------------------------------------------------------------------
local function quote(s)
    return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function readFile(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

local function alive(pid)
    local r = os.execute("kill -0 " .. pid .. " 2>/dev/null")
    return r == 0 or r == true
end

local function stopJob()
    if job then
        os.execute("kill " .. job.pid .. " 2>/dev/null")
        job = nil
    end
end

-- handlers: event = function(ev), done = function(ev), error = function(message)
local function run(args, handlers)
    stopJob()
    local out = paths.data .. "/drop-pm.out"
    os.remove(out)
    local cmd = quote(paths.bin) .. " --data " .. quote(paths.data) .. " " .. args
        .. " > " .. quote(out) .. " 2>> " .. quote(paths.data .. "/drop-pm.log") .. " & echo $!"
    local p = io.popen(cmd)
    local pid = p and p:read("*l")
    if p then p:close() end
    if not pid or pid == "" then
        handlers.error("Could not start drop-pm")
        return
    end
    job = { pid = pid, out = out, seen = 0, check = 0, handlers = handlers }
end

local function pollJob(dt)
    if not job then return end
    local j = job
    j.check = j.check - dt
    local dead = false
    if j.check <= 0 then
        j.check = 0.5
        dead = not alive(j.pid)
    end
    local s = readFile(j.out) or ""
    local n = 0
    for line in s:gmatch("([^\n]*)\n") do
        n = n + 1
        if n > j.seen then
            j.seen = n
            local ev = json.decode(line)
            if ev and ev.event == "done" then
                job = nil
                j.handlers.done(ev)
                return
            elseif ev and ev.event == "error" then
                job = nil
                j.handlers.error(ev.message or "Unknown error")
                return
            elseif ev and j.handlers.event then
                j.handlers.event(ev)
            end
        end
    end
    if dead and job == j then
        job = nil
        j.handlers.error("drop-pm stopped unexpectedly, see Data/drop-pm.log")
    end
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
local showLibrary, refreshLibrary, startLogin, checkStatus

local function fail(message, again)
    errorText, retry = message, again
    screen = "error"
end

local function busy(text)
    busyText = text
    screen = "busy"
end

local function loadLibrary()
    local s = readFile(paths.data .. "/library.json")
    games = (s and json.decode(s)) or {}
    covers = {}
    if sel > #games then sel = math.max(1, #games) end
end

local function cover(g)
    if not g.cover then return nil end
    local c = covers[g.cover]
    if c == nil then
        c = false
        local bytes = readFile(paths.data .. "/" .. g.cover)
        if bytes then
            local ok, img = pcall(function()
                return love.graphics.newImage(love.filesystem.newFileData(bytes, g.cover))
            end)
            if ok then c = img end
        end
        covers[g.cover] = c
    end
    return c or nil
end

local function editServer()
    if status.server then
        server.https = status.server:match("^https://") ~= nil
        server.address = status.server:gsub("^%a+://", ""):gsub("/$", "")
    end
    serverSel = 1
    screen = "server"
end

local function connect()
    if server.address == "" then
        keyboard = osk.new({ title = "Drop server address", value = server.address, kind = "host", maxlen = 60 },
            function(ok, value)
                keyboard = nil
                if ok then server.address = value; connect() end
            end)
        return
    end
    local url = (server.https and "https://" or "http://") .. server.address
    busy("Connecting to " .. url .. "...")
    run("server " .. quote(url), {
        done = function(ev)
            status.server = ev.server
            startLogin()
        end,
        error = function(m) fail(m, editServer) end,
    })
end

startLogin = function()
    code = nil
    screen = "login"
    run("login", {
        event = function(ev) if ev.event == "code" then code = ev.code end end,
        done = function(ev)
            status.signedIn, status.user = true, ev.user
            refreshLibrary(true)
        end,
        error = function(m) fail(m, startLogin) end,
    })
end

refreshLibrary = function(foreground)
    if foreground or #games == 0 then busy("Loading library...") end
    refreshing = "Updating library..."
    run("library", {
        event = function(ev)
            if ev.event == "progress" then
                refreshing = string.format("Updating library %d/%d", ev.current, ev.total)
                if screen == "busy" then busyText = refreshing end
            end
        end,
        done = function()
            refreshing = nil
            loadLibrary()
            showLibrary()
        end,
        error = function(m)
            refreshing = nil
            if screen == "busy" then fail(m, function() refreshLibrary(true) end) else status.offline = true end
        end,
    })
end

showLibrary = function()
    screen = "library"
end

checkStatus = function()
    busy("Connecting...")
    run("status", {
        done = function(ev)
            status = ev
            if not ev.server then
                editServer()
            elseif not ev.signedIn then
                startLogin()
            else
                loadLibrary()
                showLibrary()
                if not ev.offline then refreshLibrary(false) end
            end
        end,
        error = function(m) fail(m, checkStatus) end,
    })
end

local function quit()
    stopJob()
    love.event.quit(0)
end

local MENU = {
    { "Back to library", function() showLibrary() end },
    { "Refresh library", function() refreshLibrary(true) end },
    { "Change server", function() editServer() end },
    { "Sign out", function()
        busy("Signing out...")
        run("logout", { done = function() status.signedIn = false; games = {}; startLogin() end,
                        error = function(m) fail(m, nil) end })
    end },
    { "Quit", quit },
}

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local function moveSel(d)
    if #games == 0 then return end
    sel = math.max(1, math.min(#games, sel + d))
    local row = math.floor((sel - 1) / COLS)
    if row < top then top = row end
    if row >= top + ROWS then top = row - ROWS + 1 end
end

local function handleAction(a)
    if keyboard then keyboard:action(a); return end
    if screen == "server" then
        if a == "up" or a == "down" then
            serverSel = (serverSel + (a == "up" and -2 or 0)) % 3 + 1
        elseif a == "a" or a == "left" or a == "right" then
            if serverSel == 1 and a == "a" then
                keyboard = osk.new({ title = "Drop server address", value = server.address, kind = "host", maxlen = 60 },
                    function(ok, value) keyboard = nil; if ok then server.address = value end end)
            elseif serverSel == 2 then
                server.https = not server.https
            elseif serverSel == 3 and a == "a" then
                connect()
            end
        elseif a == "b" or a == "back" then
            if status.signedIn then showLibrary() else quit() end
        elseif a == "start" then
            connect()
        end
    elseif screen == "login" then
        if a == "b" or a == "back" then stopJob(); editServer() end
    elseif screen == "library" then
        if a == "left" then moveSel(-1)
        elseif a == "right" then moveSel(1)
        elseif a == "up" then moveSel(-COLS)
        elseif a == "down" then moveSel(COLS)
        elseif a == "lb" then moveSel(-COLS * ROWS)
        elseif a == "rb" then moveSel(COLS * ROWS)
        elseif a == "a" and games[sel] then detailScroll = 0; screen = "detail"
        elseif a == "y" and not job then refreshLibrary(false)
        elseif a == "start" or a == "back" or a == "b" then menuSel = 1; screen = "menu"
        end
    elseif screen == "detail" then
        if a == "b" or a == "back" then showLibrary()
        elseif a == "up" then detailScroll = math.max(0, detailScroll - 40)
        elseif a == "down" then detailScroll = detailScroll + 40
        end
    elseif screen == "menu" then
        if a == "up" then menuSel = (menuSel - 2) % #MENU + 1
        elseif a == "down" then menuSel = menuSel % #MENU + 1
        elseif a == "a" then MENU[menuSel][2]()
        elseif a == "b" or a == "start" or a == "back" then showLibrary()
        end
    elseif screen == "error" then
        if a == "a" and retry then retry()
        elseif a == "b" or a == "back" or (a == "a" and not retry) then
            if status.signedIn and #games > 0 then showLibrary() else editServer() end
        end
    elseif screen == "busy" then
        if a == "back" then quit() end
    end
end

local REPEAT_DELAY, REPEAT_RATE = 0.35, 0.08
local REPEATS = { up = true, down = true, left = true, right = true, lb = true, rb = true }

local function press(a)
    handleAction(a)
    if REPEATS[a] then held.action, held.t = a, REPEAT_DELAY end
end

local function release(a)
    if held.action == a then held.action = nil end
end

local PAD_MAP = {
    dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
    a = "a", b = "b", x = "x", y = "y", start = "start", back = "back",
    leftshoulder = "lb", rightshoulder = "rb",
}

function love.gamepadpressed(_, button)
    if PAD_MAP[button] then press(PAD_MAP[button]) end
end

function love.gamepadreleased(_, button)
    if PAD_MAP[button] then release(PAD_MAP[button]) end
end

local axisState = {}
function love.gamepadaxis(js, axis, value)
    if axis ~= "leftx" and axis ~= "lefty" then return end
    local st = axisState[js:getID()] or {}
    axisState[js:getID()] = st
    local neg, pos = (axis == "leftx") and "left" or "up", (axis == "leftx") and "right" or "down"
    local want = (value < -0.5) and neg or ((value > 0.5) and pos or nil)
    if st[axis] ~= want then
        if st[axis] then release(st[axis]) end
        if want then press(want) end
        st[axis] = want
    end
end

local KEY_MAP = {
    up = "up", down = "down", left = "left", right = "right",
    ["return"] = "a", kpenter = "a", space = "a", escape = "b", backspace = "b",
    pageup = "lb", pagedown = "rb", y = "y", f1 = "start", tab = "start",
}
local OSK_KEY_MAP = {
    up = "up", down = "down", left = "left", right = "right",
    ["return"] = "start", kpenter = "start", backspace = "b", escape = "back",
}

function love.keypressed(key)
    local a = (keyboard and OSK_KEY_MAP or KEY_MAP)[key]
    if a then handleAction(a) end
end

function love.textinput(t)
    if keyboard then keyboard:textinput(t) end
end

---------------------------------------------------------------------------
-- Love callbacks
---------------------------------------------------------------------------
local function updateTransform()
    local w, h = love.graphics.getDimensions()
    local s = math.min(w / VW, h / VH)
    transform.scale = s
    transform.ox = math.floor((w - VW * s) / 2)
    transform.oy = math.floor((h - VH * s) / 2)
end

function love.load(args)
    paths.bin = args[1] or "./drop-pm"
    paths.data = args[2] or "./Data"
    love.keyboard.setKeyRepeat(true)
    love.graphics.setDefaultFilter("linear", "linear")
    updateTransform()
    -- fonts at the final pixel size so text stays sharp when scaled
    local function f(px) return love.graphics.newFont(math.max(8, math.floor(px * transform.scale + 0.5))) end
    fonts.small, fonts.normal, fonts.big, fonts.title, fonts.code = f(13), f(17), f(22), f(22), f(64)
    checkStatus()
end

function love.resize()
    updateTransform()
end

function love.update(dt)
    spin = spin + dt
    pollJob(dt)
    if held.action then
        held.t = held.t - dt
        if held.t <= 0 then
            handleAction(held.action)
            held.t = REPEAT_RATE
        end
    end
end

function love.quit()
    stopJob()
end

---------------------------------------------------------------------------
-- Drawing (640x480 virtual space; text is drawn at screen resolution)
---------------------------------------------------------------------------
local function vprint(text, font, x, y, w, align)
    local s = transform.scale
    love.graphics.push()
    love.graphics.origin()
    love.graphics.translate(transform.ox, transform.oy)
    love.graphics.setFont(font)
    love.graphics.printf(text, math.floor(x * s), math.floor(y * s), math.floor(w * s), align or "left")
    love.graphics.pop()
end

local function header(subtitle)
    love.graphics.setColor(colors.panel)
    love.graphics.rectangle("fill", 0, 0, VW, 48)
    love.graphics.setColor(colors.accent)
    vprint("Drop", fonts.title, 20, 12, 200, "left")
    love.graphics.setColor(colors.dim)
    vprint(subtitle or "", fonts.small, 200, 17, VW - 220, "right")
end

local function footer(text)
    love.graphics.setColor(colors.panel)
    love.graphics.rectangle("fill", 0, VH - 32, VW, 32)
    love.graphics.setColor(colors.dim)
    vprint(text, fonts.small, 20, VH - 24, VW - 40, "center")
end

local function spinner(x, y)
    love.graphics.setColor(colors.accent)
    love.graphics.setLineWidth(4)
    local a = spin * 5
    love.graphics.arc("line", "open", x, y, 18, a, a + 4)
end

local function userName()
    local u = status.user
    return u and (u.displayName or u.username) or ""
end

local function drawServer()
    header("Server")
    vprint("Enter the address of your Drop server, for example drop.lan:3000",
        fonts.normal, 40, 80, VW - 80, "center")
    local rows = {
        { "Address", server.address ~= "" and server.address or "(not set)" },
        { "HTTPS", server.https and "On" or "Off" },
        { "Connect", "" },
    }
    for i, r in ipairs(rows) do
        local y = 150 + (i - 1) * 56
        love.graphics.setColor(i == serverSel and colors.accent or colors.row)
        love.graphics.rectangle("fill", 60, y, VW - 120, 44, 8, 8)
        love.graphics.setColor(colors.text)
        vprint(r[1], fonts.big, 80, y + 9, 200, "left")
        vprint(r[2], fonts.big, 240, y + 9, VW - 320, "right")
    end
    footer("A select   Start connect   B " .. (status.signedIn and "back" or "quit"))
end

local function drawLogin()
    header(status.server or "")
    if not code then
        spinner(VW / 2, 200)
        love.graphics.setColor(colors.text)
        vprint("Requesting a sign-in code...", fonts.normal, 40, 240, VW - 80, "center")
    else
        love.graphics.setColor(colors.text)
        vprint("Device authorization", fonts.big, 40, 80, VW - 80, "center")
        love.graphics.setColor(colors.dim)
        vprint("Open Drop in a browser on another device, choose \"Authorize client\" in your account menu and enter this code:",
            fonts.normal, 50, 120, VW - 100, "center")
        love.graphics.setColor(colors.text)
        vprint(code, fonts.code, 20, 210, VW - 40, "center")
        spinner(VW / 2, 340)
        love.graphics.setColor(colors.dim)
        vprint("Waiting for authorization...", fonts.small, 40, 370, VW - 80, "center")
    end
    footer("B change server")
end

local function drawLibrary()
    header(refreshing or ((status.offline and "Offline - " or "") .. userName()))
    if #games == 0 then
        love.graphics.setColor(colors.dim)
        vprint("Your library is empty. Add games in Drop's web store, then press Y to refresh.",
            fonts.normal, 60, 200, VW - 120, "center")
    end
    for i = top * COLS + 1, math.min(#games, (top + ROWS) * COLS) do
        local g = games[i]
        local k = i - 1 - top * COLS
        local x = GRID_X + (k % COLS) * CELL_W + (CELL_W - COVER_W) / 2
        local y = GRID_Y + math.floor(k / COLS) * CELL_H
        if i == sel then
            love.graphics.setColor(colors.accent)
            love.graphics.rectangle("fill", x - 5, y - 5, COVER_W + 10, COVER_H + 10, 6, 6)
        end
        local img = cover(g)
        if img then
            local s = math.min(COVER_W / img:getWidth(), COVER_H / img:getHeight())
            love.graphics.setColor(1, 1, 1)
            love.graphics.draw(img, x + (COVER_W - img:getWidth() * s) / 2, y + (COVER_H - img:getHeight() * s) / 2, 0, s, s)
        else
            love.graphics.setColor(colors.row)
            love.graphics.rectangle("fill", x, y, COVER_W, COVER_H, 4, 4)
            love.graphics.setColor(colors.text)
            vprint(g.name or "", fonts.small, x + 6, y + 60, COVER_W - 12, "center")
        end
    end
    local g = games[sel]
    if g then
        love.graphics.setColor(colors.text)
        vprint(g.name or "", fonts.big, 20, 418, VW - 120, "left")
        love.graphics.setColor(colors.dim)
        vprint(string.format("%d/%d", sel, #games), fonts.small, VW - 100, 424, 80, "right")
    end
    footer("A details   Y refresh   L1/R1 page   Start menu")
end

local function drawDetail()
    local g = games[sel]
    header(g.name)
    local img = cover(g)
    if img then
        local s = math.min(COVER_W / img:getWidth(), COVER_H / img:getHeight())
        love.graphics.setColor(1, 1, 1)
        love.graphics.draw(img, 30, 70, 0, s, s)
    end
    love.graphics.setColor(colors.text)
    vprint(g.name or "", fonts.big, 170, 70, VW - 200, "left")
    love.graphics.setColor(colors.dim)
    vprint(g.shortDescription or "", fonts.normal, 170, 104, VW - 200, "left")
    love.graphics.setScissor(transform.ox, transform.oy + 236 * transform.scale, VW * transform.scale, 172 * transform.scale)
    love.graphics.setColor(colors.text)
    vprint(g.description or "", fonts.small, 30, 236 - detailScroll, VW - 60, "left")
    love.graphics.setScissor()
    love.graphics.setColor(colors.warn)
    vprint("Installing and playing games is not available in this version yet.", fonts.small, 20, 420, VW - 40, "center")
    footer("Up/Down scroll   B back")
end

local function drawMenu()
    drawLibrary()
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, VW, VH)
    local h = #MENU * 46 + 60
    local y0 = (VH - h) / 2
    love.graphics.setColor(colors.panel)
    love.graphics.rectangle("fill", 160, y0, VW - 320, h, 12, 12)
    love.graphics.setColor(colors.dim)
    vprint(status.server or "", fonts.small, 170, y0 + 14, VW - 340, "center")
    for i, item in ipairs(MENU) do
        local y = y0 + 40 + (i - 1) * 46
        love.graphics.setColor(i == menuSel and colors.accent or colors.row)
        love.graphics.rectangle("fill", 180, y, VW - 360, 38, 8, 8)
        love.graphics.setColor(colors.text)
        vprint(item[1], fonts.normal, 180, y + 9, VW - 360, "center")
    end
end

local function drawError()
    header(status.server or "")
    love.graphics.setColor(colors.warn)
    vprint("Something went wrong", fonts.big, 40, 150, VW - 80, "center")
    love.graphics.setColor(colors.text)
    vprint(errorText or "", fonts.normal, 50, 200, VW - 100, "center")
    footer(retry and "A retry   B back" or "A/B back")
end

local function drawBusy()
    header(status.server or "")
    spinner(VW / 2, 210)
    love.graphics.setColor(colors.text)
    vprint(busyText, fonts.normal, 40, 250, VW - 80, "center")
    footer("Select quit")
end

local DRAW = {
    server = drawServer, login = drawLogin, library = drawLibrary, detail = drawDetail,
    menu = drawMenu, error = drawError, busy = drawBusy,
}

function love.draw()
    love.graphics.clear(0, 0, 0)
    love.graphics.push()
    love.graphics.translate(transform.ox, transform.oy)
    love.graphics.scale(transform.scale)
    love.graphics.setColor(colors.bg)
    love.graphics.rectangle("fill", 0, 0, VW, VH)
    DRAW[screen]()
    if keyboard then keyboard:draw(fonts, colors, vprint) end
    love.graphics.pop()
end
