-- Lightweight LANCommander client for Linux desktops and PortMaster handhelds: sign in, browse the
-- library, install, update, uninstall and play native Linux games, with save sync and play sessions.
--
-- usage: love src <datadir>               the UI, fullscreen; writes conf/play.sh to start a game
--        love src <datadir> --desktop     the same in a window (lancommander-light.sh)
--        love src <datadir> --keepalive   headless helper run beside the game (keepalive.lua)

local json = require("json")

local VW, VH = 640, 480

local colors = {
    bg     = { 0.06, 0.08, 0.14 },
    panel  = { 0.10, 0.14, 0.24, 0.97 },
    field  = { 0.03, 0.05, 0.10 },
    key    = { 0.17, 0.24, 0.38 },
    row    = { 0.13, 0.19, 0.32 },
    accent = { 1.00, 0.78, 0.30 },
    text   = { 0.95, 0.97, 1.00 },
    dim    = { 0.62, 0.68, 0.80 },
    warn   = { 1.00, 0.45, 0.40 },
    good   = { 0.45, 0.85, 0.55 },
}

local fonts = {}
local transform = { scale = 1, ox = 0, oy = 0 }
local paths = {}
local state = { installed = {} }

local screen = "login"      -- login | library
local keyboard = nil        -- osk while editing a field
local menu = nil            -- { title, items = { { label, fn } }, sel }
local busy = nil            -- { text, done, total }
local toast, toastTime = nil, 0

local login = { sel = 1, password = "" }
local library = { games = {}, sel = 1, top = 1, updates = {}, loaded = false, offline = false }
local depot = { games = {}, sel = 1, top = 1, loaded = false }  -- all games on the server (/api/Depot)
local covers = {}           -- media id -> Image | false (failed) | "loading"

local worker
local jobs, results

---------------------------------------------------------------------------
-- State and helpers
---------------------------------------------------------------------------
local function q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

local function save_state()
    local tmp = paths.state .. ".tmp"
    local f = io.open(tmp, "w")
    if not f then return end
    f:write(json.encode(state))
    f:close()
    os.rename(tmp, paths.state)
end

local function load_state()
    local f = io.open(paths.state, "r")
    if f then
        state = json.decode(f:read("*a")) or {}
        f:close()
    end
    state.installed = state.installed or {}
end

local function notify(text, secs)
    toast, toastTime = text, secs or 3
end

local function run(op, args, text)
    args = args or {}
    args.op = op
    args.server = args.server or state.server
    args.token = args.token or state.token
    args.games = paths.games
    jobs:push(json.encode(args))
    if text then busy = { text = text, done = 0, total = 0 } end
end

local function plain(s)
    s = tostring(s or "")
    s = s:gsub("<br%s*/?>", "\n"):gsub("</p>", "\n"):gsub("<[^>]->", "")
    s = s:gsub("&amp;", "&"):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&#39;", "'")
    s = s:gsub("&nbsp;", " "):gsub("\r", ""):gsub("\n\n+", "\n\n")
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function size_text(n)
    if not n or n <= 0 then return "" end
    if n >= 1073741824 then return ("%.1f GB"):format(n / 1073741824) end
    return ("%.1f MB"):format(n / 1048576)
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
local function refresh_library()
    local installed = {}
    for id, inst in pairs(state.installed) do installed[id] = { versionId = inst.versionId } end
    run("library", { installed = installed }, library.loaded and nil or "Loading library...")
end

-- the list on screen: the library or the depot
local function cur_list() return screen == "depot" and depot or library end
local function selected_game(list) list = list or cur_list() return list.games[list.sel] end

local function sort_games(games)
    table.sort(games, function(a, b)
        return (json.v(a.sortTitle) or a.title):lower() < (json.v(b.sortTitle) or b.title):lower()
    end)
end

-- Server unreachable: list the installed games from state.json so they can still be played
local function offline_library()
    local games = {}
    for id, inst in pairs(state.installed) do
        games[#games + 1] = { id = id, title = inst.title or id, sortTitle = inst.sortTitle,
                              description = inst.description, cover = inst.cover }
    end
    sort_games(games)
    library.games, library.updates, library.loaded, library.offline = games, {}, true, true
    library.sel, library.top = 1, 1
    screen = "library"
end

-- Upload the saves of games played while the server was unreachable
local function sync_saves()
    for id, inst in pairs(state.installed) do
        if inst.unsynced then run("finish", { id = id, inst = inst }, "Uploading save...") end
    end
end

local function request_cover(game)
    if not game or not game.cover or covers[game.cover] ~= nil then return end
    local rel = "covers/" .. game.cover .. ".img"
    if love.filesystem.getInfo(rel) then
        local ok, img = pcall(love.graphics.newImage, rel)
        covers[game.cover] = ok and img or false
        return
    end
    if library.offline then return end
    covers[game.cover] = "loading"
    run("cover", { id = game.cover, media = game.cover, file = paths.covers .. "/" .. game.cover .. ".img",
                   width = math.floor(200 * transform.scale) })
end

local function open_depot()
    if library.offline then notify("Offline: press Y to reconnect") return end
    screen = "depot"
    run("depot", {}, depot.loaded and nil or "Loading depot...")
end

local function add_to_library(game)
    if game.inLibrary then notify("Already in your library") return end
    run("add", { id = game.id }, "Adding " .. game.title .. "...")
end

local function install(game)
    if library.offline then notify("Offline: press Y to reconnect") return end
    local inst = state.installed[game.id]
    run("install", { id = game.id, dir = inst and inst.dir }, inst and "Updating..." or "Installing...")
end

local function uninstall(game)
    local inst = state.installed[game.id]
    if not inst then return end
    run("uninstall", { id = game.id, dir = inst.dir }, "Removing...")
end

local function expand(s, inst)
    local host = (state.server or ""):gsub("^%a+://", ""):gsub("[:/].*$", "")
    local w, h = love.graphics.getDimensions()
    if LC_DESKTOP then w, h = love.window.getDesktopDimensions() end
    s = tostring(s or "")
    s = s:gsub("{InstallDir}", (inst.dir:gsub("%%", "%%%%")))
    s = s:gsub("{ServerAddress}", ((state.server or ""):gsub("%%", "%%%%")))
    s = s:gsub("{ServerHost}", host)
    s = s:gsub("{DisplayWidth}", tostring(w)):gsub("{DisplayHeight}", tostring(h))
    return (s:gsub("\\", "/"))
end

-- Write conf/play.sh for the start script and quit; the script runs it with the keep-alive
-- helper and starts this launcher again afterwards, which uploads the save.
local function start_game(id, action)
    local inst = state.installed[id]
    local exe = expand(action.path, inst)
    if exe:sub(1, 1) ~= "/" then exe = inst.dir .. "/" .. exe end
    local wd = json.v(action.workingDirectory)
    wd = (wd and wd ~= "") and expand(wd, inst) or inst.dir
    if wd:sub(1, 1) ~= "/" then wd = inst.dir .. "/" .. wd end
    local args = expand(json.v(action.arguments) or "", inst)
    local f = io.open(paths.play, "w")
    if not f then notify("Cannot write " .. paths.play) return end
    -- sourced by the start script; the arguments are shell words, as the server stores them
    f:write("# Written by the LANCommander launcher\n")
    f:write("GAME_EXE=" .. q(exe) .. "\n")
    f:write("GAME_DIR=" .. q(wd) .. "\n")
    f:write("GAME_ARGS=(" .. args .. ")\n")
    f:close()
    -- uploaded by the launcher after the game, or later if the server is unreachable then
    inst.unsynced = true
    state.pending = { id = id, started = os.time() }
    save_state()
    love.event.quit(0)
end

local function play(game)
    run("prepare", { id = game.id, inst = state.installed[game.id], offline = library.offline },
        "Starting " .. game.title .. "...")
end

local function game_menu(game)
    local inst = state.installed[game.id]
    local items = {}
    if inst then
        items[#items + 1] = { "Play", function() play(game) end }
        if library.updates[game.id] then
            items[#items + 1] = { "Update to " .. library.updates[game.id], function() install(game) end }
        elseif not library.offline then
            items[#items + 1] = { "Reinstall", function() install(game) end }
        end
        items[#items + 1] = { "Uninstall", function()
            menu = { title = "Uninstall " .. game.title .. "?", sel = 2, items = {
                { "Yes, delete the game files", function() uninstall(game) end },
                { "Cancel", function() end },
            } }
        end }
    else
        items[#items + 1] = { "Install", function() install(game) end }
    end
    items[#items + 1] = { "Cancel", function() end }
    menu = { title = game.title, items = items, sel = 1 }
end

local function account_menu()
    menu = { title = "LANCommander", sel = 1, items = {
        { "Browse depot", open_depot },
        { "Refresh library", refresh_library },
        { "Sign out", function()
            state.token = nil
            save_state()
            screen = "login"
            library = { games = {}, sel = 1, top = 1, updates = {}, loaded = false }
            depot = { games = {}, sel = 1, top = 1, loaded = false }
        end },
        { "Quit", function() love.event.quit(0) end },
        { "Cancel", function() end },
    } }
end

---------------------------------------------------------------------------
-- Results from the worker
---------------------------------------------------------------------------
local handle = {}

function handle.login(r)
    state.server = r.res.server
    state.username = login.username
    save_state()
    login.password = ""
    screen = "library"
    refresh_library()
end

function handle.library(r)
    local games = r.res.games
    sort_games(games)
    local cur = selected_game(library)
    library.games, library.updates, library.loaded, library.offline = games, r.res.updates or {}, true, false
    library.sel = 1
    for i, g in ipairs(games) do if cur and g.id == cur.id then library.sel = i end end
    -- keep the details of installed games for the offline list
    for _, g in ipairs(games) do
        local inst = state.installed[g.id]
        if inst then
            inst.title, inst.sortTitle, inst.description, inst.cover = g.title, g.sortTitle, g.description, g.cover
        end
    end
    save_state()
    sync_saves()
    request_cover(selected_game())
end

function handle.depot(r)
    local games = r.res.games
    sort_games(games)
    local cur = selected_game(depot)
    depot.games, depot.loaded, depot.sel = games, true, 1
    for i, g in ipairs(games) do if cur and g.id == cur.id then depot.sel = i end end
    request_cover(selected_game())
end

function handle.add(r)
    for _, g in ipairs(depot.games) do if g.id == r.res.id then g.inLibrary = true end end
    notify("Added to your library", 2)
    refresh_library()
end

function handle.cover(r)
    local rel = "covers/" .. r.res.media .. ".img"
    local ok, img = pcall(love.graphics.newImage, rel)
    covers[r.res.media] = ok and img or false
end

function handle.install(r)
    local res = r.res
    local old = state.installed[res.id]
    res.saveDate = old and old.saveDate
    state.installed[res.id] = res
    library.updates[res.id] = nil
    save_state()
    notify((old and "Updated " or "Installed ") .. (res.title or ""), 2.5)
end

function handle.uninstall(r)
    state.installed[r.res.id] = nil
    save_state()
    notify("Uninstalled", 2)
end

function handle.prepare(r)
    local res = r.res
    local inst = state.installed[res.id]
    inst.manifest = res.manifest
    inst.saveDate = res.saveDate
    save_state()
    if #res.actions == 0 then notify("No Linux play action for this game") return end
    if #res.actions == 1 then start_game(res.id, res.actions[1]) return end
    local items = {}
    for _, a in ipairs(res.actions) do
        items[#items + 1] = { json.v(a.name) or "Play", function() start_game(res.id, a) end }
    end
    items[#items + 1] = { "Cancel", function()
        run("finish", { id = res.id, inst = inst, nosave = true })
    end }
    menu = { title = inst.title or "Play", items = items, sel = 1 }
end

function handle.finish(r)
    local res = r.res
    local inst = state.installed[res.id]
    if inst then
        inst.saveDate = res.saveDate
        if not res.nosave then inst.unsynced = nil end
    end
    save_state()
    if res.uploaded then notify("Save uploaded", 2) end
end

local function on_result(r)
    if r.op == "progress" then
        if busy then busy.text, busy.done, busy.total = r.text, r.done, r.total end
        return
    end
    if r.op ~= "cover" then busy = nil end
    if type(r.token) == "table" and (r.op == "login" or state.token)
            and r.token.accessToken ~= (state.token or {}).accessToken then
        state.token = r.token
        save_state()
    end
    if r.ok then
        handle[r.op](r)
        return
    end
    if r.op == "cover" then
        if r.id then covers[r.id] = false end
        return
    end
    if r.op == "finish" then
        -- the game stays marked unsynced, so the save is uploaded next time the server is reached
        notify("Save not uploaded (" .. tostring(r.err) .. "), will retry later", 4)
        return
    end
    if r.op == "library" and tostring(r.err):find("401") then
        state.token = nil
        save_state()
        screen = "login"
        notify("Please sign in again", 3)
        return
    end
    if r.op == "library" or (r.op == "login" and tostring(r.err):find("Cannot reach") and next(state.installed)) then
        offline_library()
        notify("Offline: installed games only", 3)
        return
    end
    notify(tostring(r.err), 4)
end

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local LOGIN_ITEMS = {
    { id = "server", label = "Server" },
    { id = "username", label = "Username" },
    { id = "password", label = "Password" },
    { id = "_signin", label = "Sign in" },
    { id = "_quit", label = "Quit" },
}

local function edit_login(it)
    local opts = { title = it.label, value = login[it.id], maxlen = 64 }
    if it.id == "server" then opts.kind = "host"
    elseif it.id == "password" then opts.kind = "password"
    else opts.kind = "text" end
    keyboard = require("osk").new(opts, function(ok, value)
        keyboard = nil
        if ok then login[it.id] = value end
    end)
end

local function sign_in()
    if (login.server or "") == "" then notify("Enter the server address") return end
    if (login.username or "") == "" then notify("Enter your username") return end
    run("login", { server = login.server, username = login.username, password = login.password, token = false },
        "Signing in...")
end

local function login_action(a)
    local it = LOGIN_ITEMS[login.sel]
    if a == "up" then login.sel = (login.sel - 2) % #LOGIN_ITEMS + 1
    elseif a == "down" then login.sel = login.sel % #LOGIN_ITEMS + 1
    elseif a == "start" then sign_in()
    elseif a == "back" then love.event.quit(0)
    elseif a == "a" then
        if it.id == "_signin" then sign_in()
        elseif it.id == "_quit" then love.event.quit(0)
        else edit_login(it) end
    end
end

local ROWS = 11
-- up/down/left/right move the selection of a list; returns false for other actions
local function list_move(list, a)
    local n = #list.games
    if a == "up" and n > 0 then list.sel = (list.sel - 2) % n + 1
    elseif a == "down" and n > 0 then list.sel = list.sel % n + 1
    elseif a == "left" and n > 0 then list.sel = math.max(1, list.sel - ROWS)
    elseif a == "right" and n > 0 then list.sel = math.min(n, list.sel + ROWS)
    else return false end
    if list.sel < list.top then list.top = list.sel end
    if list.sel >= list.top + ROWS then list.top = list.sel - ROWS + 1 end
    request_cover(selected_game(list))
    return true
end

local function depot_action(a)
    if list_move(depot, a) then return end
    local game = selected_game(depot)
    if a == "a" and game then add_to_library(game)
    elseif a == "b" then screen = "library"
    elseif a == "y" then run("depot", {})
    elseif a == "start" then account_menu()
    elseif a == "back" then love.event.quit(0)
    end
end

local function library_action(a)
    if list_move(library, a) then return end
    local game = selected_game(library)
    if a == "a" and game then
        if state.installed[game.id] then play(game) else install(game) end
    elseif a == "x" and game then game_menu(game)
    elseif a == "y" then refresh_library()
    elseif a == "start" then account_menu()
    elseif a == "back" then love.event.quit(0)
    end
end

local function menu_action(a)
    local n = #menu.items
    if a == "up" then menu.sel = (menu.sel - 2) % n + 1
    elseif a == "down" then menu.sel = menu.sel % n + 1
    elseif a == "a" then
        local fn = menu.items[menu.sel][2]
        menu = nil
        fn()
    elseif a == "b" or a == "back" then menu = nil end
end

local function handle_action(a)
    if busy then return end
    if keyboard then keyboard:action(a) return end
    if menu then menu_action(a) return end
    if screen == "login" then login_action(a)
    elseif screen == "depot" then depot_action(a)
    else library_action(a) end
end

local held = { action = nil, t = 0 }
local REPEAT_DELAY, REPEAT_RATE = 0.35, 0.08
local DIRS = { up = true, down = true, left = true, right = true }

local function press(a)
    handle_action(a)
    if DIRS[a] then held.action, held.t = a, REPEAT_DELAY end
end

local function release(a)
    if held.action == a then held.action = nil end
end

local PAD_MAP = {
    dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
    a = "a", b = "b", x = "x", y = "y", start = "start", back = "back",
    leftshoulder = "left", rightshoulder = "right",
}

function love.gamepadpressed(_, b) if PAD_MAP[b] then press(PAD_MAP[b]) end end
function love.gamepadreleased(_, b) if PAD_MAP[b] then release(PAD_MAP[b]) end end

local axisState = {}
function love.gamepadaxis(js, axis, value)
    if axis ~= "leftx" and axis ~= "lefty" then return end
    local st = axisState[js:getID()] or {}
    axisState[js:getID()] = st
    local neg = (axis == "leftx") and "left" or "up"
    local pos = (axis == "leftx") and "right" or "down"
    local want = (value < -0.5) and neg or ((value > 0.5) and pos or nil)
    if st[axis] ~= want then
        if st[axis] then release(st[axis]) end
        if want then press(want) end
        st[axis] = want
    end
end

local KEY_MAP = {
    up = "up", down = "down", left = "left", right = "right", ["return"] = "a", kpenter = "a",
    space = "a", escape = "back", backspace = "b", x = "x", y = "y", tab = "start",
}
local OSK_KEY_MAP = {
    up = "up", down = "down", left = "left", right = "right",
    ["return"] = "start", kpenter = "start", backspace = "b", escape = "back",
}

function love.keypressed(key)
    local a = (keyboard and OSK_KEY_MAP or KEY_MAP)[key]
    if a then handle_action(a) end
end

function love.textinput(t)
    if keyboard then keyboard:textinput(t) end
end

---------------------------------------------------------------------------
-- Love callbacks
---------------------------------------------------------------------------
local function update_transform()
    local w, h = love.graphics.getDimensions()
    local s = math.min(w / VW, h / VH)
    transform.scale = s
    transform.ox = math.floor((w - VW * s) / 2)
    transform.oy = math.floor((h - VH * s) / 2)
    local function f(px) return love.graphics.newFont(math.max(8, math.floor(px * s + 0.5))) end
    fonts.small, fonts.normal, fonts.big, fonts.title, fonts.logo = f(13), f(17), f(22), f(22), f(36)
    fonts.button, fonts.tiny = f(12), f(9)
end

function love.resize() update_transform() end

function love.load(args)
    paths.dir = args[1] or love.filesystem.getSource() .. "/.."
    if LC_KEEPALIVE then
        require("keepalive")(paths.dir)
        love.event.quit(0)
        return
    end
    paths.conf = paths.dir .. "/conf"
    paths.state = paths.conf .. "/state.json"
    paths.play = paths.conf .. "/play.sh"
    paths.games = paths.dir .. "/games"
    -- on a desktop the source folder may be read-only. createDirectory also mounts the save
    -- directory, which Love skips at startup when it does not exist yet
    if LC_DESKTOP then love.filesystem.createDirectory("covers") end
    paths.covers = (LC_DESKTOP and love.filesystem.getSaveDirectory() or love.filesystem.getSource()) .. "/covers"
    os.execute("mkdir -p " .. q(paths.conf) .. " " .. q(paths.games) .. " " .. q(paths.covers))

    love.keyboard.setKeyRepeat(true)
    update_transform()

    jobs = love.thread.getChannel("lc_jobs")
    results = love.thread.getChannel("lc_results")
    worker = love.thread.newThread("worker.lua")
    worker:start()

    load_state()
    login.server = state.server and state.server:gsub("^http://", "") or ""
    login.username = state.username or ""
    -- the last game has exited: its save is uploaded once the library has loaded (sync_saves)
    if state.pending then
        local inst = state.installed[state.pending.id]
        if inst then inst.unsynced = true end -- state.json from an older version
        state.pending = nil
        save_state()
    end
    if state.token and state.server then
        screen = "library"
        refresh_library()
    end
end

function love.update(dt)
    while true do
        local raw = results:pop()
        if not raw then break end
        local r = json.decode(raw)
        if r then on_result(r) end
    end
    local err = worker:getError()
    if err then
        busy = nil
        notify("Worker error: " .. err, 6)
        print(err)
        worker = love.thread.newThread("worker.lua")
        worker:start()
    end
    if held.action then
        held.t = held.t - dt
        if held.t <= 0 then handle_action(held.action); held.t = REPEAT_RATE end
    end
    if toast then
        toastTime = toastTime - dt
        if toastTime <= 0 then toast = nil end
    end
end

-- text is drawn at screen resolution for sharpness; the rest in a 640x480 space
local function vprint(text, font, x, y, w, align)
    local s = transform.scale
    love.graphics.push()
    love.graphics.origin()
    love.graphics.translate(transform.ox, transform.oy)
    love.graphics.setFont(font)
    love.graphics.printf(text, math.floor(x * s), math.floor(y * s), math.floor(w * s), align or "left")
    love.graphics.pop()
end

local function clip(text, font, w)
    w = w * transform.scale
    if font:getWidth(text) <= w then return text end
    while #text > 1 and font:getWidth(text .. "...") > w do
        text = text:sub(1, -2)
        while #text > 1 and text:byte(-1) >= 0x80 and text:byte(-1) < 0xC0 do text = text:sub(1, -2) end
    end
    return text .. "..."
end

-- Button hints ("A play   Up/Down move   Start sign in", items 3+ spaces apart) drawn as button
-- shapes: face buttons as circles, Start/Select/L/R as pills, directions as a d-pad with those arms lit.
-- Drawn at screen resolution like vprint, centred on the row y..y+h of the 640x480 space.
local DPAD = { ["Up/Down"] = { "up", "down" }, ["Left/Right"] = { "left", "right" },
    Up = { "up" }, Down = { "down" }, Left = { "left" }, Right = { "right" }, ["D-pad"] = { "up", "down", "left", "right" } }

local function draw_button(b, x, cy, s, draw)
    local g = love.graphics
    local r = math.floor(9 * s + 0.5)
    if #b == 1 then
        if draw then
            g.setColor(colors.text)
            g.circle("fill", x + r, cy, r)
            g.setColor(colors.bg)
            g.setFont(fonts.button)
            g.print(b, math.floor(x + r - fonts.button:getWidth(b) / 2), math.floor(cy - fonts.button:getHeight() / 2))
        end
        return 2 * r
    end
    local lit = DPAD[b]
    if lit then
        local a = math.floor(6 * s + 0.5)
        local x0, y0 = x, math.floor(cy - 1.5 * a)
        local arm = { up = { 1, 0 }, down = { 1, 2 }, left = { 0, 1 }, right = { 2, 1 } }
        if draw then
            g.setColor(colors.dim[1], colors.dim[2], colors.dim[3], 0.45)
            g.rectangle("fill", x0 + a, y0, a, 3 * a)
            g.rectangle("fill", x0, y0 + a, 3 * a, a)
            g.setColor(colors.text)
            for _, d in ipairs(lit) do g.rectangle("fill", x0 + arm[d][1] * a, y0 + arm[d][2] * a, a, a) end
        end
        return 3 * a
    end
    local label = b:upper()
    local w = fonts.tiny:getWidth(label) + 2 * math.floor(6 * s + 0.5)
    if draw then
        local rr = label:match("^[LR]%d?$") and math.floor(3 * s + 0.5) or r
        g.setColor(colors.text)
        g.rectangle("fill", x, cy - r, w, 2 * r, rr, rr)
        g.setColor(colors.bg)
        g.setFont(fonts.tiny)
        g.print(label, math.floor(x + (w - fonts.tiny:getWidth(label)) / 2), math.floor(cy - fonts.tiny:getHeight() / 2))
    end
    return w
end

local function draw_hints(text, y, h)
    local s = transform.scale
    local items = {}
    for item in (text .. "   "):gmatch("(.-)%s%s%s+") do
        local b, label = item:match("^(%S+)%s*(.*)$")
        if b then items[#items + 1] = { b, label } end
    end
    local gap1, gap2 = math.floor(5 * s + 0.5), math.floor(16 * s + 0.5)
    local total = 0
    for i, it in ipairs(items) do
        total = total + draw_button(it[1], 0, 0, s, false) + gap1 + fonts.small:getWidth(it[2]) + (i > 1 and gap2 or 0)
    end
    love.graphics.push()
    love.graphics.origin()
    love.graphics.translate(transform.ox, transform.oy)
    local x, cy = math.floor((VW * s - total) / 2), math.floor((y + h / 2) * s)
    for _, it in ipairs(items) do
        x = x + draw_button(it[1], x, cy, s, true) + gap1
        love.graphics.setColor(colors.dim)
        love.graphics.setFont(fonts.small)
        love.graphics.print(it[2], x, math.floor(cy - fonts.small:getHeight() / 2))
        x = x + fonts.small:getWidth(it[2]) + gap2
    end
    love.graphics.pop()
end

local function hint_bar(text)
    love.graphics.setColor(0, 0, 0, 0.35)
    love.graphics.rectangle("fill", 0, VH - 30, VW, 30)
    draw_hints(text, VH - 30, 30)
end

local function draw_login()
    love.graphics.setColor(colors.text)
    vprint("LANCommander", fonts.logo, 0, 44, VW, "center")
    love.graphics.setColor(colors.dim)
    vprint("Sign in to your LANCommander server", fonts.small, 0, 92, VW, "center")
    local y = 140
    for i, it in ipairs(LOGIN_ITEMS) do
        local s = (i == login.sel)
        if it.id:sub(1, 1) == "_" then
            y = y + (it.id == "_signin" and 14 or 0)
            love.graphics.setColor(s and colors.accent or colors.row)
            love.graphics.rectangle("fill", 200, y, VW - 400, 34, 17, 17)
            love.graphics.setColor(s and colors.bg or colors.text)
            vprint(it.label, fonts.big, 200, y + 5, VW - 400, "center")
            y = y + 46
        else
            if s then
                love.graphics.setColor(colors.accent[1], colors.accent[2], colors.accent[3], 0.18)
                love.graphics.rectangle("fill", 60, y, VW - 120, 36, 8, 8)
                love.graphics.setColor(colors.accent)
                love.graphics.rectangle("line", 60, y, VW - 120, 36, 8, 8)
            end
            love.graphics.setColor(s and colors.accent or colors.text)
            vprint(it.label, fonts.normal, 76, y + 8, 140, "left")
            local val = login[it.id] or ""
            if it.id == "password" then val = string.rep("*", #val) end
            love.graphics.setColor(s and colors.text or colors.dim)
            vprint(clip(val, fonts.normal, VW - 320), fonts.normal, 220, y + 8, VW - 296, "right")
            y = y + 44
        end
    end
    love.graphics.setColor(colors.dim)
    vprint("Server address as host:port, e.g. 192.168.1.10:1337 (plain HTTP)", fonts.small, 40, VH - 64,
           VW - 80, "center")
    hint_bar("A edit   Up/Down move   Start sign in   Select quit")
end

-- the library and the depot share this screen; the depot marks games already in the library
local function draw_library()
    local list = cur_list()
    local in_depot = (list == depot)
    -- header
    love.graphics.setColor(colors.text)
    vprint(in_depot and "Depot" or "Library", fonts.title, 20, 12, 300, "left")
    -- server status dot: green online, red offline, grey while loading
    local who = clip((state.username or "") .. " @ " .. (state.server or ""):gsub("^http://", ""), fonts.small, 300)
    love.graphics.setColor(colors.dim)
    vprint(who, fonts.small, VW - 320, 18, 300, "right")
    local s = transform.scale  -- fonts are measured in screen pixels
    local dot_x, dot_y = VW - 20 - fonts.small:getWidth(who) / s - 12, 18 + fonts.small:getHeight() / s / 2
    love.graphics.setColor(library.offline and colors.warn or library.loaded and colors.good or colors.dim)
    love.graphics.circle("fill", dot_x, dot_y, 6)
    love.graphics.setColor(0, 0, 0, 0.5)
    love.graphics.circle("line", dot_x, dot_y, 6)
    if library.offline then
        love.graphics.setColor(colors.warn)
        vprint("Offline", fonts.small, dot_x - 110, 18, 100, "right")
    end

    local list_x, list_w, top_y, row_h = 12, 300, 48, 34
    if #list.games == 0 then
        love.graphics.setColor(colors.dim)
        vprint(in_depot and (depot.loaded and "The server has no games for your account." or "Loading...")
               or library.offline and "Server not reachable and no games installed.\nPress Y to retry."
               or library.loaded and "Your library is empty.\nStart > Browse depot to add games."
               or "Loading...", fonts.normal, list_x, 120, list_w, "center")
    end
    for i = list.top, math.min(#list.games, list.top + ROWS - 1) do
        local g = list.games[i]
        local y = top_y + (i - list.top) * row_h
        local s = (i == list.sel)
        love.graphics.setColor(s and colors.accent or colors.row)
        love.graphics.rectangle("fill", list_x, y, list_w, row_h - 4, 6, 6)
        local inst = state.installed[g.id]
        local mark_w = 0
        if (in_depot and g.inLibrary) or (not in_depot and inst) then
            local upd = not in_depot and library.updates[g.id]
            love.graphics.setColor(upd and colors.warn or colors.good)
            love.graphics.circle("fill", list_x + list_w - 14, y + (row_h - 4) / 2, 5)
            mark_w = 20
        end
        love.graphics.setColor(s and colors.bg or colors.text)
        vprint(clip(g.title, fonts.normal, list_w - 20 - mark_w), fonts.normal, list_x + 10, y + 6,
               list_w - 20 - mark_w, "left")
    end
    if #list.games > ROWS then
        love.graphics.setColor(colors.dim)
        vprint(("%d / %d"):format(list.sel, #list.games), fonts.small, list_x, top_y + ROWS * row_h,
               list_w, "center")
    end

    -- details
    local g = selected_game()
    local dx, dw = 328, VW - 340
    if g then
        love.graphics.setColor(colors.panel)
        love.graphics.rectangle("fill", dx, 48, dw, 390, 8, 8)
        local img = g.cover and covers[g.cover]
        local cy = 58
        if type(img) == "userdata" then
            local iw, ih = img:getDimensions()
            local s = math.min((dw - 20) / iw, 200 / ih)
            love.graphics.setColor(1, 1, 1)
            love.graphics.draw(img, dx + (dw - iw * s) / 2, cy, 0, s, s)
            cy = cy + ih * s + 8
        else
            cy = cy + 4
        end
        love.graphics.setColor(colors.accent)
        vprint(g.title, fonts.normal, dx + 10, cy, dw - 20, "center")
        cy = cy + 26
        local inst = state.installed[g.id]
        local status
        if in_depot then
            inst = nil
            status = g.inLibrary and "In your library" or "Not in your library"
        elseif inst then
            status = "Installed" .. (inst.version and (" - v" .. inst.version) or "")
            if library.updates[g.id] then status = status .. "\nUpdate available: v" .. library.updates[g.id] end
        else
            status = "Not installed"
        end
        love.graphics.setColor((in_depot and g.inLibrary) and colors.good
                               or inst and (library.updates[g.id] and colors.warn or colors.good) or colors.dim)
        vprint(status, fonts.small, dx + 10, cy, dw - 20, "center")
        cy = cy + (library.updates[g.id] and inst and 38 or 22)
        local desc = plain(g.description)
        if desc ~= "" and cy < 400 then
            love.graphics.setColor(colors.dim)
            love.graphics.setScissor(transform.ox + (dx + 10) * transform.scale, transform.oy + cy * transform.scale,
                                     (dw - 20) * transform.scale, (430 - cy) * transform.scale)
            vprint(desc, fonts.small, dx + 10, cy, dw - 20, "left")
            love.graphics.setScissor(transform.ox, transform.oy, VW * transform.scale, VH * transform.scale)
        end
    end

    if in_depot then
        hint_bar((g and not g.inLibrary and "A add to library   " or "") .. "B library   Y refresh   Start account"
                 .. "   Select quit")
        return
    end
    local game_a = g and (state.installed[g.id] and "A play" or "A install") or ""
    hint_bar(game_a .. "   X game menu   Y " .. (library.offline and "reconnect" or "refresh")
             .. "   Start account   Select quit")
end

local function draw_menu()
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, VW, VH)
    local n = #menu.items
    local h = 70 + n * 38
    local y0 = math.floor((VH - h) / 2)
    love.graphics.setColor(colors.panel)
    love.graphics.rectangle("fill", 110, y0, VW - 220, h, 12, 12)
    love.graphics.setColor(colors.accent)
    vprint(clip(menu.title, fonts.big, VW - 260), fonts.big, 110, y0 + 14, VW - 220, "center")
    for i, it in ipairs(menu.items) do
        local y = y0 + 54 + (i - 1) * 38
        local s = (i == menu.sel)
        love.graphics.setColor(s and colors.accent or colors.row)
        love.graphics.rectangle("fill", 140, y, VW - 280, 32, 8, 8)
        love.graphics.setColor(s and colors.bg or colors.text)
        vprint(it[1], fonts.normal, 140, y + 6, VW - 280, "center")
    end
end

local function draw_busy()
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, VW, VH)
    love.graphics.setColor(colors.panel)
    love.graphics.rectangle("fill", 100, 180, VW - 200, 120, 12, 12)
    love.graphics.setColor(colors.text)
    vprint(busy.text or "", fonts.big, 100, 200, VW - 200, "center")
    local bx, bw, by = 130, VW - 260, 248
    love.graphics.setColor(colors.field)
    love.graphics.rectangle("fill", bx, by, bw, 18, 6, 6)
    love.graphics.setColor(colors.accent)
    if busy.total and busy.total > 0 then
        local p = math.min(1, busy.done / busy.total)
        love.graphics.rectangle("fill", bx, by, bw * p, 18, 6, 6)
        love.graphics.setColor(colors.dim)
        vprint(size_text(busy.done) .. " / " .. size_text(busy.total), fonts.small, 100, by + 24, VW - 200, "center")
    else
        -- indeterminate: a block sliding back and forth
        local t = love.timer.getTime()
        local p = (math.sin(t * 2.5) + 1) / 2
        love.graphics.rectangle("fill", bx + (bw - 80) * p, by, 80, 18, 6, 6)
        if busy.done and busy.done > 0 then
            love.graphics.setColor(colors.dim)
            vprint(size_text(busy.done), fonts.small, 100, by + 24, VW - 200, "center")
        end
    end
end

function love.draw()
    love.graphics.clear(colors.bg)
    love.graphics.push()
    love.graphics.translate(transform.ox, transform.oy)
    love.graphics.scale(transform.scale)
    love.graphics.setScissor(transform.ox, transform.oy, VW * transform.scale, VH * transform.scale)

    if screen == "login" then draw_login() else draw_library() end
    if menu then draw_menu() end
    if keyboard then
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", 0, 0, VW, VH)
        keyboard:draw(fonts, colors, vprint, draw_hints)
    end
    if busy then draw_busy() end
    if toast then
        love.graphics.setColor(0, 0, 0, 0.85)
        love.graphics.rectangle("fill", 60, 420, VW - 120, 28, 8, 8)
        love.graphics.setColor(colors.warn)
        vprint(clip(toast, fonts.normal, VW - 140), fonts.normal, 60, 424, VW - 120, "center")
    end

    love.graphics.setScissor()
    love.graphics.pop()
end
