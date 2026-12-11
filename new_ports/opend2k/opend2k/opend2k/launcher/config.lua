-- OpenD2K launcher settings. Edits the game's own conf/settings.ini (flat key=value lines; other
-- keys are kept). Mouse speed goes to opend2k.cfg (sourced by OpenD2K.sh). A changed graphics
-- preset is applied by the game on the next start: conf/apply_preset holds it for OpenD2K.sh.

local config = {
    title = "OpenD2K",
    subtitle = "Dune 2000 rebuild",
    help = "In game: left stick moves the cursor, A / B click, D-pad scrolls.",
    items = {
        { id = "graphicsPreset", label = "Graphics", kind = "choice",
          choices = { { "original", "Original (1998)" }, { "enhanced", "Enhanced 2D" } },
          help = "Enhanced 2D has a modern UI and effects; it is heavier on slow devices." },
        { id = "controls", label = "Controls", kind = "choice",
          choices = { { "original", "Original" }, { "modern", "Modern" } },
          help = "Modern: right click moves and attacks, left click selects." },
        { id = "renderResolution", label = "Render resolution", kind = "choice",
          choices = { { "auto", "Auto" }, { "full", "Full" }, { "half", "Half" } },
          help = "Half is faster in Enhanced 2D." },
        { id = "uiScale", label = "Interface size", kind = "choice",
          choices = { { "auto", "Auto" }, { "100", "100%" }, { "125", "125%" }, { "150", "150%" },
                      { "175", "175%" }, { "200", "200%" } } },
        { id = "cursorSize", label = "Cursor size", kind = "choice",
          choices = { { "auto", "Auto" }, { "100", "100%" }, { "150", "150%" }, { "200", "200%" },
                      { "300", "300%" } } },
        { id = "fpsLimit", label = "Frame rate limit", kind = "choice",
          choices = { { "-1", "Display" }, { "60", "60" }, { "30", "30" } },
          help = "30 saves battery and helps slow devices." },
        { id = "cutscenes", label = "Cutscenes", kind = "choice",
          choices = { { "1", "On" }, { "0", "Off" } } },
        { id = "MOUSE_SCALE", label = "Mouse speed", kind = "choice",
          choices = { { "8192", "Slow" }, { "6144", "Normal" }, { "4096", "Fast" }, { "3072", "Faster" } },
          help = "How fast the left stick moves the cursor." },
    },
}

local DEFAULTS = {
    graphicsPreset = "original", controls = "original", renderResolution = "auto", uiScale = "auto",
    cursorSize = "auto", fpsLimit = "-1", cutscenes = "1", MOUSE_SCALE = "6144",
}

-- conf/settings.ini -> conf/apply_preset and opend2k.cfg next to conf/
local function dir(path) return path:match("^(.*)/") or "." end
local function cfgPath(path) return dir(dir(path)) .. "/opend2k.cfg" end

local function readLines(path)
    local lines, f = {}, io.open(path, "r")
    if f then
        for l in f:lines() do lines[#lines + 1] = l end
        f:close()
    end
    return lines
end

local function writeLines(path, lines)
    local f, err = io.open(path, "w")
    if not f then return false, err end
    f:write(table.concat(lines, "\n"), "\n")
    f:close()
    return true
end

local loadedPreset

function config.load(path)
    local v = {}
    for k, d in pairs(DEFAULTS) do v[k] = d end
    for _, l in ipairs(readLines(path)) do
        local k, val = l:match("^([%w_]+)=(.*)$")
        if k and v[k] and k ~= "MOUSE_SCALE" then v[k] = val end
    end
    for _, l in ipairs(readLines(cfgPath(path))) do
        local n = l:match("^MOUSE_SCALE=(%d+)$")
        if n then v.MOUSE_SCALE = n end
    end
    -- presets the launcher does not offer (3D, custom) show as Enhanced
    if v.graphicsPreset ~= "original" then v.graphicsPreset = "enhanced" end
    loadedPreset = v.graphicsPreset
    return v
end

function config.save(path, v)
    local lines, done = readLines(path), {}
    for i, l in ipairs(lines) do
        local k = l:match("^([%w_]+)=")
        if k and v[k] and k ~= "MOUSE_SCALE" then lines[i], done[k] = k .. "=" .. v[k], true end
    end
    for _, it in ipairs(config.items) do
        if it.id ~= "MOUSE_SCALE" and not done[it.id] then lines[#lines + 1] = it.id .. "=" .. v[it.id] end
    end
    local ok, err = writeLines(path, lines)
    if not ok then return false, err end
    if v.graphicsPreset ~= loadedPreset then
        ok, err = writeLines(dir(path) .. "/apply_preset", { v.graphicsPreset })
        if not ok then return false, err end
        loadedPreset = v.graphicsPreset
    end
    return writeLines(cfgPath(path), { "MOUSE_SCALE=" .. v.MOUSE_SCALE })
end

return config
