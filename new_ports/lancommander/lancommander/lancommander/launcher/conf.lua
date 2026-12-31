-- LANCommander client. With --keepalive it runs headless beside a game (keepalive.lua);
-- with --desktop it opens in a window instead of fullscreen.

LC_KEEPALIVE = false
LC_DESKTOP = false
for _, a in ipairs(arg or {}) do
    if a == "--keepalive" then LC_KEEPALIVE = true end
    if a == "--desktop" then LC_DESKTOP = true end
end

function love.conf(t)
    t.identity = "lancommander"
    t.version = "11.4"
    t.console = false

    t.modules.audio = false
    t.modules.sound = false
    t.modules.physics = false
    t.modules.video = false
    t.modules.touch = false

    if LC_KEEPALIVE then
        t.window = nil
        for _, m in ipairs({ "window", "graphics", "image", "font", "joystick", "keyboard", "mouse" }) do
            t.modules[m] = false
        end
        return
    end

    t.window.title = "LANCommander"
    t.window.width = 640
    t.window.height = 480
    t.window.fullscreen = true
    t.window.fullscreentype = "desktop"
    t.window.vsync = 1
    if LC_DESKTOP then
        t.window.fullscreen = false
        t.window.resizable = true
        t.window.width, t.window.height = 960, 720
        t.window.minwidth, t.window.minheight = 640, 480
    end
end
