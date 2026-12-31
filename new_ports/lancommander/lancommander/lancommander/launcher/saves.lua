-- Save sync in LANCommander's archive format, so saves move between this client and the
-- official launchers: a stored zip with Manifest.yml at the root and each file under
-- Files/<savePathId>/<path relative to the save path's working directory>.

local zipwriter = require("zipwriter")

local saves = {}

local LINUX = 2

function saves.q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

-- os.execute returns true or the exit status (0 = success), depending on how LuaJIT was built
local function sh(cmd)
    local ok = os.execute(cmd)
    return ok == true or ok == 0
end

local function v(x) if x == nil or (type(x) == "table" and next(x) == nil and getmetatable(x)) then return nil end return x end

-- {InstallDir}, %VAR% (environment, %HOME%-style), backslashes to slashes
function saves.expand(path, install_dir)
    path = tostring(path or ""):gsub("{InstallDir}", (install_dir:gsub("%%", "%%%%")))
    path = path:gsub("\\", "/")
    path = path:gsub("%%([%w_]+)%%", function(name)
        if name == "MyDocuments" or name == "Desktop" then return os.getenv("HOME") end
        return os.getenv(name) or os.getenv(name:upper())
    end)
    return (path:gsub("/+$", ""))
end

local function deflate(path, install_dir)
    local i = path:find(install_dir, 1, true)
    if i == 1 then path = "{InstallDir}" .. path:sub(#install_dir + 1) end
    return (path:gsub("^/+", ""))
end

local function supported(sp)
    local p = tonumber(v(sp.platforms) or v(sp.Platforms) or 0) or 0
    return p == 0 or math.floor(p / LINUX) % 2 == 1
end

local function is_file_type(sp) return (tonumber(v(sp.type)) or 0) == 0 end

local function workdir(sp, install_dir)
    local wd = v(sp.workingDirectory)
    if not wd or wd == "" then wd = "{InstallDir}" end
    return saves.expand(wd, install_dir)
end

-- all regular files under dir (or dir itself if it is a file), as absolute paths
local function list_files(dir)
    local out = {}
    local p = io.popen("find " .. saves.q(dir) .. " -type f 2>/dev/null")
    if p then
        for line in p:lines() do out[#out + 1] = line end
        p:close()
    end
    return out
end

local function relative(path, wd)
    if path:sub(1, #wd + 1) == wd .. "/" then return path:sub(#wd + 2) end
    return nil
end

local function entry_name(path, wd, install_dir)
    return relative(path, wd) or deflate(path, install_dir)
end

local function lua_pattern_from_regex(rx)
    -- .NET regexes are not Lua patterns; cover the usual save-path forms (literal text,
    -- '.', '.*', '\.', '^', '$', character classes) and fall back to a plain substring match.
    local ok, pat = pcall(function()
        local p = rx:gsub("%%", "%%%%"):gsub("\\%.", "%%."):gsub("\\d", "%%d"):gsub("\\w", "[%%w_]")
            :gsub("\\/", "/"):gsub("%-", "%%-")
        return p
    end)
    return ok and pat or nil
end

local function regex_match(rx, s)
    local pat = lua_pattern_from_regex(rx)
    if pat then
        local ok, m = pcall(string.find, s, pat)
        if ok then return m ~= nil end
    end
    return s:find(rx, 1, true) ~= nil
end

local function yq(s)
    if s == nil then return "" end
    return "'" .. tostring(s):gsub("'", "''") .. "'"
end

-- Manifest.yml as the SDK writes it (PascalCase). Only what a restore reads is included.
function saves.manifest_yaml(m)
    local out = {
        "Id: " .. tostring(m.id),
        "Title: " .. yq(v(m.title)),
        "Version: " .. yq(v(m.version)),
        "SavePaths:",
    }
    for _, sp in ipairs(v(m.savePaths) or {}) do
        out[#out + 1] = "- Id: " .. tostring(sp.id)
        out[#out + 1] = "  Type: " .. (is_file_type(sp) and "File" or "Registry")
        out[#out + 1] = "  Path: " .. yq(v(sp.path))
        out[#out + 1] = "  WorkingDirectory: " .. yq(v(sp.workingDirectory))
        out[#out + 1] = "  IsRegex: " .. tostring(v(sp.isRegex) == true)
        out[#out + 1] = "  Platforms: " .. tostring(tonumber(v(sp.platforms)) or 0)
    end
    return table.concat(out, "\n") .. "\n"
end

-- Pack the game's save files into zip_path. Returns the number of files packed (0 = no save).
function saves.pack(m, install_dir, zip_path)
    local entries, seen = {}, {}
    for _, sp in ipairs(v(m.savePaths) or {}) do
        if is_file_type(sp) and supported(sp) and v(sp.path) then
            local wd = workdir(sp, install_dir)
            local base = "Files/" .. tostring(sp.id) .. "/"
            local files
            if v(sp.isRegex) == true then
                files = {}
                for _, f in ipairs(list_files(wd)) do
                    if regex_match(sp.path, entry_name(f, wd, install_dir)) then files[#files + 1] = f end
                end
            else
                local p = saves.expand(sp.path, install_dir)
                if p:sub(1, 1) ~= "/" then p = wd .. "/" .. p end
                files = list_files(p)
            end
            for _, f in ipairs(files) do
                if not f:find("/%.lancommander/") then
                    local name = base .. entry_name(f, wd, install_dir)
                    if not seen[name] then
                        seen[name] = true
                        entries[#entries + 1] = { name = name, path = f }
                    end
                end
            end
        end
    end
    if #entries == 0 then return 0 end
    local z, err = zipwriter.create(zip_path)
    if not z then return nil, err end
    z:add("Manifest.yml", saves.manifest_yaml(m))
    for _, e in ipairs(entries) do
        local f = io.open(e.path, "rb")
        if f then
            z:add(e.name, f:read("*a"))
            f:close()
        end
    end
    z:close()
    return #entries
end

-- Restore a save archive downloaded from the server into the install directory, using the
-- current manifest's save paths. Returns the number of files restored.
function saves.restore(m, install_dir, zip_path, tmp_dir)
    os.execute("rm -rf " .. saves.q(tmp_dir) .. " && mkdir -p " .. saves.q(tmp_dir))
    -- unzip exits with 1 for warnings only (e.g. backslashes in archives made on Windows)
    if not sh("unzip -oq " .. saves.q(zip_path) .. " -d " .. saves.q(tmp_dir) .. " >/dev/null 2>&1; [ $? -le 1 ]") then
        return nil, "cannot extract save archive"
    end
    local root = tmp_dir .. "/Files"
    if #list_files(root) == 0 then root = tmp_dir .. "/Saves" end -- legacy layout
    local count = 0
    for _, sp in ipairs(v(m.savePaths) or {}) do
        if is_file_type(sp) and supported(sp) then
            local wd = workdir(sp, install_dir)
            local src = root .. "/" .. tostring(sp.id)
            for _, f in ipairs(list_files(src)) do
                local rel = f:sub(#src + 2)
                local dest = saves.expand(rel, install_dir)
                if dest:sub(1, 1) ~= "/" then dest = wd .. "/" .. dest end
                local dir = dest:match("^(.*)/[^/]*$")
                if dir then os.execute("mkdir -p " .. saves.q(dir)) end
                os.remove(dest)
                if os.rename(f, dest) or sh("cp -f " .. saves.q(f) .. " " .. saves.q(dest)) then
                    count = count + 1
                end
            end
        end
    end
    os.execute("rm -rf " .. saves.q(tmp_dir))
    return count
end

return saves
