-- FooBillard++ launcher: Play and the controls image; the game's own options menu keeps its settings

local config = {
    title = "FooBillard++",
    subtitle = "3D billiards",
    help = "Settings are in the game's Options menu.",
    items = {},
}

function config.load() return {} end
function config.save() return true end

return config
