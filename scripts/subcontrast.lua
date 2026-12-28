-- subcontrast.lua
-- Copyright (c) 2026 iK4w4 — MIT License (see LICENSE at the repo root).
--
-- High-contrast subtitle background toggle for mpv-cinema.
-- Bound to `Alt+o` (see input.conf).
--
-- The problem it fixes: the pack's subtitle style uses a fully
-- transparent background (sub-back-color='#00000000' in mpv.conf),
-- which looks clean on dark scenes but turns white-on-white over
-- bright ones — snow, sky, white walls — where the outline alone
-- is not enough to read. That hits low-vision viewers hardest,
-- and it hits everyone on bright anime / outdoor footage.
--
-- Alt+o puts a dark box behind the subtitles; Alt+o again
-- takes it away. Nothing changes unless you press it: the
-- default look is untouched. Once on, it stays on across
-- files until you toggle it off or quit mpv — so if every
-- file is bright, you press it once, not once per file.
--
-- It composes with the installer's own subtitle choice instead
-- of clobbering it: the "large subtitles" installer answer sets
-- sub-back-color='#80000000' (a 50% black box) in the installed
-- mpv.conf. This script reads that configured value once at load
-- and stores it as the base; OFF restores exactly that value,
-- whatever it was — transparent for a manual install, the
-- installer's 50% box for an installer user. ON always sets a
-- stronger 80% black box ('#cc000000'). The stored base is
-- passed back verbatim, never parsed, so no assumption is made
-- about how mpv prints a colour.
--
-- Plain .srt subtitles only, like the rest of the custom style
-- block in mpv.conf: with sub-ass-override=no, ASS subtitles
-- keep their own styles, so the toggle does nothing for them.
-- The script is the only writer of sub-back-color in this pack;
-- changing it by hand (console, another script) while the
-- toggle is on will desync the label — press Alt+o twice to
-- resync (OFF restores the base it read at load).
--
-- Keys (see input.conf): Alt+o toggles the background. The `#!`
-- menu comment on the binding keeps it listed under
-- Subtitles > High-Contrast Background.

local mp = require 'mp'

local CONTRAST = "#cc000000" -- 80% black box behind the subtitles
local DEFAULT_BASE = "#00000000" -- transparent, the mpv.conf default

-- The configured background, read once at load. If the property
-- is unreadable for any reason, fall back to the mpv.conf
-- default rather than failing the script.
local base = mp.get_property("sub-back-color") or DEFAULT_BASE
if base == "" then base = DEFAULT_BASE end

local on = false

local function toggle_contrast()
    on = not on
    if on then
        mp.set_property("sub-back-color", CONTRAST)
        mp.osd_message("Subtitle background: ON — high contrast", 3)
    else
        mp.set_property("sub-back-color", base)
        mp.osd_message("Subtitle background: OFF", 3)
    end
end

mp.add_key_binding("alt+o", "toggle-contrast", toggle_contrast)
mp.register_script_message("toggle-contrast", toggle_contrast)
