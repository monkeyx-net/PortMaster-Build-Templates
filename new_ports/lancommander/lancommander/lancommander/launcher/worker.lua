-- Background thread: all network and disk work, so the UI keeps drawing.
-- Jobs and results are JSON strings on the "lc_jobs" / "lc_results" channels.

require("love.filesystem")
local json = require("json")
local api = require("api")
local saves = require("saves")
local socket = require("socket")

local jobs = love.thread.getChannel("lc_jobs")
local results = love.thread.getChannel("lc_results")

local v = json.v
local q = saves.q
local LINUX = 2

local function progress(text, done, total)
    results:push(json.encode({ op = "progress", text = text, done = done or 0, total = total or 0 }))
end

local function sh(cmd)
    local ok = os.execute(cmd)
    return ok == true or ok == 0
end

local function for_linux(p)
    p = tonumber(v(p)) or 0
    return p == 0 or math.floor(p / LINUX) % 2 == 1
end

local function cover_id(game)
    for _, m in ipairs(v(game.media) or {}) do
        if tonumber(v(m.type)) == 1 then return m.id end
    end
end

-- Linux "play" actions (Primary type), ordered as on the server
local function play_actions(manifest)
    local list = {}
    for _, a in ipairs(v(manifest.actions) or {}) do
        if tonumber(v(a.type)) == 1 and for_linux(a.platforms) and v(a.path) then list[#list + 1] = a end
    end
    table.sort(list, function(a, b) return (tonumber(v(a.sortOrder)) or 0) < (tonumber(v(b.sortOrder)) or 0) end)
    return list
end

local function safe_dir(manifest)
    local d = v(manifest.directoryName) or v(manifest.title) or tostring(manifest.id)
    d = d:gsub("[^%w%._%- ]", ""):gsub("^[%.%s]+", "")
    if d == "" then d = tostring(manifest.id) end
    return d
end

local handlers = {}

function handlers.login(c, job)
    c.base = api.new(job.server).base
    local ok, err = c:login(job.username, job.password)
    if not ok then error(err, 0) end
    return { server = c.base }
end

function handlers.library(c, job)
    local games, err = c:get_json("/api/Library/Games")
    if not games then error(err, 0) end
    local out = {}
    for _, g in ipairs(games) do
        out[#out + 1] = {
            id = g.id, title = v(g.title) or "?", sortTitle = v(g.sortTitle),
            description = v(g.description), releasedOn = v(g.releasedOn), cover = cover_id(g),
        }
    end
    -- newer versions of installed games
    local updates = {}
    for id, inst in pairs(job.installed or {}) do
        local m = c:get_json("/api/Games/" .. id .. "/Manifest")
        if type(m) == "table" and v(m.versionId) and v(m.versionId) ~= inst.versionId then
            updates[id] = v(m.version) or "new"
        end
    end
    return { games = out, updates = updates }
end

-- every game the server offers this user (respecting its collection restrictions)
function handlers.depot(c)
    local res, err = c:get_json("/api/Depot")
    if not res then error(err, 0) end
    local out = {}
    for _, g in ipairs(v(res.games) or {}) do
        local cover = v(g.cover)
        out[#out + 1] = {
            id = g.id, title = v(g.title) or "?", sortTitle = v(g.sortTitle),
            description = v(g.description), inLibrary = v(g.inLibrary) == true,
            cover = type(cover) == "table" and v(cover.id) or nil,
        }
    end
    return { games = out }
end

function handlers.add(c, job)
    local path = "/api/Library/AddToLibrary/" .. job.id
    local status, res = c:post(path)
    if status == 401 and c:refresh() then status, res = c:post(path) end
    if not status then error("Cannot reach server: " .. tostring(res), 0) end
    if status ~= 200 then error("Could not add the game (HTTP " .. tostring(status) .. ")", 0) end
    return { id = job.id }
end

function handlers.cover(c, job)
    local tmp = job.file .. ".part"
    local ok = c:download("/api/Media/" .. job.media .. "/Thumbnail?width=" .. job.width, tmp)
    if not ok then ok = c:download("/api/Media/" .. job.media .. "/Download", tmp) end
    if not ok then error("no cover", 0) end
    os.rename(tmp, job.file)
    return { file = job.file, media = job.media }
end

function handlers.install(c, job)
    progress("Reading game details...")
    local m, err = c:get_json("/api/Games/" .. job.id .. "/Manifest")
    if not m then error(err, 0) end
    if #play_actions(m) == 0 then
        error("This game has no Linux play action on the server", 0)
    end
    local total = 0
    for _, a in ipairs(v(m.archives) or {}) do
        if v(a.version) == v(m.version) or total == 0 then total = tonumber(v(a.compressedSize)) or total end
    end
    sh("mkdir -p " .. q(job.games))
    local zip = job.games .. "/.download.zip"
    local last = 0
    local ok, derr = c:download("/api/Games/" .. job.id .. "/Download", zip, function(done)
        local now = socket.gettime()
        if now - last > 0.2 then last = now; progress("Downloading...", done, total) end
    end)
    if not ok then error("Download failed: " .. tostring(derr), 0) end
    local dir = (job.dir and job.dir ~= "") and job.dir or (job.games .. "/" .. safe_dir(m))
    progress("Installing...")
    sh("mkdir -p " .. q(dir))
    local unzipped = sh("unzip -oq " .. q(zip) .. " -d " .. q(dir))
    os.remove(zip)
    if not unzipped then error("Could not extract the game (disk full?)", 0) end
    -- zip archives made on Windows lose the exec bit
    for _, a in ipairs(play_actions(m)) do
        local exe = saves.expand(a.path, dir)
        if exe:sub(1, 1) ~= "/" then exe = dir .. "/" .. exe end
        sh("chmod +x " .. q(exe) .. " 2>/dev/null")
    end
    return { id = job.id, title = v(m.title), dir = dir, version = v(m.version), versionId = v(m.versionId),
             manifest = m }
end

function handlers.uninstall(_, job)
    if job.dir and job.dir:find(job.games, 1, true) == 1 then sh("rm -rf " .. q(job.dir)) end
    return { id = job.id }
end

-- Before playing: refresh the manifest, fetch a newer save from the server, start the session.
-- Offline, the stored manifest is used and the local save is kept.
function handlers.prepare(c, job)
    local inst = job.inst
    if job.offline then
        return { id = job.id, manifest = inst.manifest, saveDate = inst.saveDate,
                 actions = play_actions(inst.manifest or {}) }
    end
    progress("Checking saves...")
    local m = c:get_json("/api/Games/" .. job.id .. "/Manifest")
    if type(m) ~= "table" then m = inst.manifest end
    local status, latest = c:get("/api/Saves/Game/" .. job.id .. "/Latest")
    local save_date = inst.saveDate
    -- a save not uploaded yet (played offline) is newer than the server's
    if not inst.unsynced and status == 200 and type(latest) == "table" and v(latest.createdOn)
            and v(latest.createdOn) ~= inst.saveDate then
        progress("Downloading save...")
        local zip = job.games .. "/.save.zip"
        if c:download("/api/Saves/Game/" .. job.id .. "/Latest/Download", zip) then
            local n, err = saves.restore(m, inst.dir, zip, job.games .. "/.save")
            if not n then error("Save restore failed: " .. tostring(err), 0) end
            save_date = v(latest.createdOn)
        end
        os.remove(zip)
    end
    local s = c:get("/api/Games/" .. job.id .. "/Started")
    return { id = job.id, manifest = m, saveDate = save_date, actions = play_actions(m), online = s == 200 }
end

-- After playing: upload the save and end the session
function handlers.finish(c, job)
    local inst = job.inst
    progress("Uploading save...")
    local zip = job.games .. "/.save.zip"
    local n = 0
    if not job.nosave then n = saves.pack(inst.manifest, inst.dir, zip) end
    local save_date = inst.saveDate
    local uploaded = false
    if n and n > 0 then
        local status, res = c:upload("/api/Saves/Game/" .. job.id .. "/Upload?platform=Linux",
                                     "game-" .. job.id .. "-save", zip)
        if status == 401 and c:refresh() then
            status, res = c:upload("/api/Saves/Game/" .. job.id .. "/Upload?platform=Linux",
                                   "game-" .. job.id .. "-save", zip)
        end
        if status == 200 and type(res) == "table" then
            uploaded = true
            -- remember the server's timestamp so the next start doesn't download it again
            local st, latest = c:get("/api/Saves/Game/" .. job.id .. "/Latest")
            if st == 200 and type(latest) == "table" then save_date = v(latest.createdOn) end
        end
    end
    os.remove(zip)
    c:get("/api/Games/" .. job.id .. "/Stopped")
    if n and n > 0 and not uploaded then error("upload failed", 0) end
    return { id = job.id, saveDate = save_date, files = n or 0, uploaded = uploaded, nosave = job.nosave }
end

while true do
    local raw = jobs:demand()
    local job = json.decode(raw)
    if job then
        local c = api.new(job.server, job.token)
        local ok, res = pcall(handlers[job.op], c, job)
        results:push(json.encode({
            op = job.op, ok = ok, res = ok and res or nil, err = (not ok) and tostring(res) or nil,
            token = c.token, id = job.id, tag = job.tag,
        }))
    end
end
