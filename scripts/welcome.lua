-- welcome.lua
-- Copyright (c) 2026 iK4w4 — MIT License (see LICENSE at the repo root).
--
-- First-run welcome for mpv-cinema.
--
-- A new user opening mpv for the first time has no idea what the
-- pack's keys do (F1 dialogue, g smooth motion, n denoise,
-- Ctrl+1..4 upscalers, w waveform, i stats). This script shows a
-- short welcome with the essential keys once, on the first file
-- played, then never again: it leaves a marker file in the config
-- directory. `script-message-to welcome show-again` (F2, or Utilities
-- > Welcome in the menu) shows it again on demand.
--
-- The last line names the two things nothing else in-player told
-- a first-time user: b opens the next file, and F2 shows this
-- welcome again. Without them, a user who missed the 10 s window
-- had no way back to the keys except the README.
--
-- If the marker cannot be written (read-only config), the welcome
-- still shows at most once per session, so it never nags.
-- Set enabled=no in script-opts/welcome.conf to turn the
-- automatic first-run show off; F2 still shows it on demand.

local mp = require 'mp'
local msg = require 'mp.msg'
local options = require 'mp.options'

local opts = {
    enabled = true,
    duration = 10,
}
options.read_options(opts, "welcome")

local shown_this_session = false

local function marker_path()
    -- ~~/ is the config root; same idiom as wave.lua. (The
    -- "config" property is a yes/no option, not a path.)
    local config = mp.command_native({"expand-path", "~~/"})
    if not config or config == "" then
        return nil
    end
    if config:sub(-1) == "/" or config:sub(-1) == "\\" then
        return config .. ".welcome-shown"
    end
    return config .. "/.welcome-shown"
end

local function marker_exists()
    local path = marker_path()
    if not path then
        return false
    end
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

local function write_marker()
    local path = marker_path()
    if not path then
        return
    end
    local f = io.open(path, "w")
    if f then
        f:write("mpv-cinema welcome shown\n")
        f:close()
    else
        msg.warn("welcome: could not write marker " .. path)
    end
end

local function show_welcome()
    local duration = tonumber(opts.duration) or 10
    if duration < 1 then duration = 1 end
    if duration > 30 then duration = 30 end
    mp.osd_message(
        "mpv-cinema — welcome!\n" ..
        "F1 dialogue · g smooth motion · n denoise\n" ..
        "Ctrl+1..4 upscalers · w waveform · i stats\n" ..
        "Right-click for the full menu · TAB hides the UI\n" ..
        "b opens a file · F2 shows this again",
        duration
    )
end

mp.register_event("file-loaded", function()
    if not opts.enabled or shown_this_session then
        return
    end
    shown_this_session = true
    if marker_exists() then
        return
    end
    write_marker()
    show_welcome()
end)

-- F2 always works, even with enabled=no: that option only
-- stops the automatic first-run show above.
mp.register_script_message("show-again", function()
    show_welcome()
end)
