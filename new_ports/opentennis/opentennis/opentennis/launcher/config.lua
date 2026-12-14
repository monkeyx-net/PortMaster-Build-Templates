-- OpenTennis launcher: frame rate and vsync, kept in the game's settings.txt ("key = value" lines,
-- which the game also writes from its own Settings menu); the other lines are left as they are

local config = {
    title = "OpenTennis",
    subtitle = "Hot Shots Tennis remaster",
    help = "More graphics options are in the game's Settings menu.",
    items = {
        { id = "frame_limit", label = "Frame rate", kind = "choice",
          choices = { { "30", "30 fps" }, { "60", "60 fps" } },
          help = "30 fps is steadier on slow devices (RK3326, H700). Changing it turns Auto graphics off" },
        { id = "vsync", label = "VSync", kind = "choice",
          choices = { { "on", "On" }, { "off", "Off" } },
          help = "Off can raise the frame rate where frames miss the screen's refresh" },
    },
}

local loaded = {}

function config.load(path)
    local values = { frame_limit = "60", vsync = "on" }
    local f = io.open(path, "r")
    if f then
        for line in f:lines() do
            local k, v = line:match("^%s*([%w_]+)%s*=%s*(%S+)")
            if k == "frame_limit" or k == "vsync" then values[k] = v end
        end
        f:close()
    end
    loaded = { frame_limit = values.frame_limit, vsync = values.vsync }
    return values
end

function config.save(path, values)
    -- a frame rate picked here sticks: the game's Auto graphics would swap it with its presets
    if values.frame_limit ~= loaded.frame_limit then values.auto_graphics = "off" end
    local lines, seen = {}, {}
    local f = io.open(path, "r")
    if f then
        for text in f:lines() do
            local k = text:match("^%s*([%w_]+)%s*=")
            local line = text
            if (k == "frame_limit" or k == "vsync" or k == "auto_graphics") and values[k] then
                line = k .. " = " .. values[k]
                seen[k] = true
            end
            lines[#lines + 1] = line
        end
        f:close()
    elseif values.frame_limit == loaded.frame_limit and values.vsync == loaded.vsync then
        -- no settings.txt yet and nothing changed: leave the game's own first-run choice alone
        return true
    end
    for _, k in ipairs({ "frame_limit", "vsync", "auto_graphics" }) do
        if not seen[k] and values[k] then lines[#lines + 1] = k .. " = " .. values[k] end
    end
    local out, err = io.open(path, "w")
    if not out then return false, err end
    out:write(table.concat(lines, "\n") .. "\n")
    out:close()
    return true
end

return config
