-- Endless Sky launcher: edits conf/preferences.txt (the game's own settings file, "key value"
-- lines; keys with spaces are quoted). Other lines are kept as they are.

LAUNCHER_AUTOSTART = 5

-- The largest interface size the game allows on this screen (endless-sky-zoom.patch): it must fit
-- 780x500 logical pixels, in steps of 10% (80% at 640x480, 90% at 720x720, 140% at 1280x720,
-- 210% at 1920x1080). The player and ship info screens use a smaller size while they are open.
local w, h = love.window.getDesktopDimensions()
local maxZoom = math.floor(math.min(100 * w / 780, 100 * h / 500) / 10) * 10

local config = {
    title = "Endless Sky",
    subtitle = "Space exploration, trading and combat",
    help = "All of these are also in the game's Preferences.",
    items = {
        { id = "zoom", label = "Interface size", kind = "choice",
          choices = { { 100, "100%" }, { 120, "120%" }, { 150, "150%" }, { 200, "200%" } },
          help = "Largest that fits this screen: " .. maxZoom .. "%.",
          -- below 110% no choice changes anything: the game uses maxZoom
          visible = function() return maxZoom > 100 end },
        { id = "font size", label = "Text size", kind = "choice",
          choices = { { 0, "Small (14 px)" }, { 1, "Medium (16 px)" }, { 2, "Large (18 px)" } },
          help = "Text of conversations, descriptions, missions and flight messages (not the menus). "
              .. "Large is easier to read on small screens; Small fits more." },
        { id = "view zoom", label = "Flight view", kind = "choice",
          choices = { { 2, "Far (50%)" }, { 3, "70%" }, { 4, "Normal (100%)" }, { 5, "140%" }, { 6, "Close (200%)" } },
          help = "Camera zoom while flying. Far shows more space around your ship but smaller ships; "
              .. "Close shows less, with bigger ships." },
        { id = "Defer loading images", label = "Load images when needed", kind = "choice",
          choices = { { 1, "On" }, { 0, "Off" } },
          help = "Planet, star and landscape images load only when shown. Keep On with 1 GB of RAM." },
        { id = "Reduce large graphics", label = "Reduce large graphics", kind = "choice",
          choices = { { 0, "Off" }, { 1, "Largest only" }, { 2, "All" } },
          help = "Halves big images to save memory. Try it if the game closes by itself." },
    },
}

local DEFAULTS = { zoom = 150, ["font size"] = 2, ["view zoom"] = 4,
    ["Defer loading images"] = 1, ["Reduce large graphics"] = 0 }

-- The key and value of a preferences line ("key value" or "\"key with spaces\" value")
local function parse(line)
    local key, rest = line:match('^"([^"]*)"%s*(.*)$')
    if not key then key, rest = line:match('^(%S+)%s*(.*)$') end
    return key, rest
end

function config.load(path)
    local v = {}
    for k, d in pairs(DEFAULTS) do v[k] = d end
    local f = io.open(path, "r")
    if f then
        for line in f:lines() do
            local key, rest = parse(line)
            if key and v[key] ~= nil then v[key] = tonumber(rest:match("^(%S+)")) or v[key] end
        end
        f:close()
    end
    -- Only the sizes that fit this screen (the game would lower a larger one to maxZoom)
    local zoom = config.items[1]
    for i = #zoom.choices, 2, -1 do
        if zoom.choices[i][1] > maxZoom then table.remove(zoom.choices, i) end
    end
    if maxZoom > 100 and zoom.choices[#zoom.choices][1] < maxZoom then
        zoom.choices[#zoom.choices + 1] = { maxZoom, maxZoom .. "%" }
    end
    if maxZoom > 100 and v.zoom > maxZoom then v.zoom = maxZoom end
    -- Keep a zoom set in the game's Preferences (e.g. 130%) instead of falling back to the first choice
    local known = false
    for _, c in ipairs(zoom.choices) do known = known or c[1] == v.zoom end
    if not known then
        local i = 1
        while zoom.choices[i] and zoom.choices[i][1] < v.zoom do i = i + 1 end
        table.insert(zoom.choices, i, { v.zoom, v.zoom .. "%" })
    end
    return v
end

function config.save(path, values)
    local lines, done = {}, {}
    local f = io.open(path, "r")
    if f then
        for line in f:lines() do
            local key = parse(line)
            if key and values[key] ~= nil then
                line = (key:find(" ") and '"' .. key .. '"' or key) .. " " .. values[key]
                done[key] = true
            end
            lines[#lines + 1] = line
        end
        f:close()
    end
    for key, value in pairs(values) do
        if not done[key] then lines[#lines + 1] = (key:find(" ") and '"' .. key .. '"' or key) .. " " .. value end
    end
    f = io.open(path, "w")
    if not f then return false, "cannot write " .. path end
    f:write(table.concat(lines, "\n") .. "\n")
    f:close()
    return true
end

return config
