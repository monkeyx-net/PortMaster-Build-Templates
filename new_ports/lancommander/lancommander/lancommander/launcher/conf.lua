-- LANCommander client. With --keepalive it runs headless beside a game (keepalive.lua).

LC_KEEPALIVE = false
for _, a in ipairs(arg or {}) do
    if a == "--keepalive" then LC_KEEPALIVE = true end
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
end
