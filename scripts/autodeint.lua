-- This script uses the lavfi idet filter to automatically insert the
-- appropriate deinterlacing filter based on a short section of the
-- currently playing video.
--
-- It registers the key-binding ctrl+d, which when pressed, inserts the filters
-- ``vf=idet,lavfi-pullup,idet``. After 4 seconds, it removes these
-- filters and decides whether the content is progressive, interlaced, or
-- telecined and the interlacing field dominance.
--
-- Based on this information, it may set mpv's ``deinterlace`` property (which
-- usually inserts the bwdif filter), or insert the ``pullup`` filter if the
-- content is telecined.  It also sets field dominance with lavfi setfield.
--
-- OPTIONS:
-- The detection time is set in script-opts/autodeint.conf
-- (detect_seconds, default 4). It can also be overridden on the
-- command line with
--
-- --script-opts=autodeint-detect_seconds=<number of seconds>
--
-- A longer time lets idet collect more data on hard cases
-- (slow fades, mostly-static scenes); a shorter one decides
-- faster. Values are clamped to 1–30 seconds.
--
-- To see counts of the various types of frames for each detection phase,
-- the verbosity can be increased with
--
-- --msg-level=autodeint=v

require "mp.msg"

local options = require 'mp.options'

local script_name = mp.get_script_name()
local detect_label = string.format("%s-detect", script_name)
local pullup_label = string.format("%s", script_name)
local dominance_label = string.format("%s-dominance", script_name)
local ivtc_detect_label = string.format("%s-ivtc-detect", script_name)
local timer
local progressive, interlaced_tff, interlaced_bff, interlaced, invalid = 0, 1, 2, 3, 4
local previous_deinterlace

-- Number of seconds to gather idet data. Set in
-- script-opts/autodeint.conf (or --script-opts on the command
-- line) — read_options handles both, same idiom as the other
-- scripts in this pack. Clamped to 1–30: 0 or negative would
-- fire the timer before idet has gathered anything, and over
-- 30 s holds the detection filters on screen far longer than
-- useful. A non-numeric value keeps the default 4.
local opts = {
    detect_seconds = 4,
}
options.read_options(opts, "autodeint")
opts.detect_seconds = tonumber(opts.detect_seconds) or 4
if opts.detect_seconds < 1 then opts.detect_seconds = 1 end
if opts.detect_seconds > 30 then opts.detect_seconds = 30 end
local detect_seconds = opts.detect_seconds

local function del_filter_if_present(label)
    -- necessary because mp.command('vf del @label:filter') raises an
    -- error if the filter doesn't exist
    local vfs = mp.get_property_native("vf")

    for i,vf in pairs(vfs) do
        if vf["label"] == label then
            table.remove(vfs, i)
            mp.set_property_native("vf", vfs)
            return true
        end
    end
    return false
end

local function add_vf(label, filter)
    return mp.command(('vf add @%s:%s'):format(label, filter))
end

local function stop_detect()
    del_filter_if_present(detect_label)
    del_filter_if_present(ivtc_detect_label)
    timer = nil
end

-- Undo a detection that produced no verdict: remove every filter
-- it inserted and put the deinterlace setting back as it was
-- (mpv.conf sets deinterlace=auto; detection forces it off, and
-- leaving it off would break auto-deinterlace for later files).
local function abort_detect()
    stop_detect()
    del_filter_if_present(dominance_label)
    del_filter_if_present(pullup_label)
    if previous_deinterlace then
        mp.set_property("deinterlace", previous_deinterlace)
        previous_deinterlace = nil
    end
end

local function judge(label)
    -- get the metadata
    local result = mp.get_property_native(string.format("vf-metadata/%s", label))
    if not result then
        -- Detection was interrupted (seek/stop during the detect
        -- window) or the filter never ran. That is NOT a progressive
        -- verdict: conflating the two made a missing post-pullup
        -- result read as "telecined" and left pullup installed.
        mp.msg.warn(label .. ": no idet metadata (detection interrupted?) - aborting")
        return invalid
    end
    local num_tff          = tonumber(result["lavfi.idet.multiple.tff"]) or 0
    local num_bff          = tonumber(result["lavfi.idet.multiple.bff"]) or 0
    local num_progressive  = tonumber(result["lavfi.idet.multiple.progressive"]) or 0
    local num_undetermined = tonumber(result["lavfi.idet.multiple.undetermined"]) or 0
    local num_interlaced   = num_tff + num_bff
    local num_determined   = num_interlaced + num_progressive

    mp.msg.verbose(label.." progressive    = "..num_progressive)
    mp.msg.verbose(label.." interlaced-tff = "..num_tff)
    mp.msg.verbose(label.." interlaced-bff = "..num_bff)
    mp.msg.verbose(label.." undetermined   = "..num_undetermined)

    if num_determined == 0 then
        -- All-zero, or only undetermined frames (static scene):
        -- no evidence either way, so no verdict.
        mp.msg.warn(label .. ": idet determined no frames - aborting")
        return invalid
    end
    if num_determined < num_undetermined then
        mp.msg.warn("majority undetermined frames")
    end
    if num_progressive > 20*num_interlaced then
        return progressive
    elseif num_tff > 10*num_bff then
        return interlaced_tff
    elseif num_bff > 10*num_tff then
        return interlaced_bff
    else
        return interlaced
    end
end

local function select_filter()
    -- handle the first detection filter results
    local verdict = judge(detect_label)
    local ivtc_verdict = judge(ivtc_detect_label)
    local dominance = "auto"
    if verdict == invalid or ivtc_verdict == invalid then
        abort_detect()
        return
    end
    if verdict == progressive then
        mp.msg.info("progressive: doing nothing")
        abort_detect()
        return
    else
        if verdict == interlaced_tff then
            dominance = "tff"
            add_vf(dominance_label, 'setfield=mode='..dominance)
        elseif verdict == interlaced_bff then
            dominance = "bff"
            add_vf(dominance_label, 'setfield=mode='..dominance)
        else
            del_filter_if_present(dominance_label)
        end
    end

    -- handle the ivtc detection filter results
    if ivtc_verdict == progressive then
        mp.msg.info(string.format("telecined with %s field dominance: using pullup", dominance))
        stop_detect()
    else
        mp.msg.info("interlaced with " .. dominance ..
                    " field dominance: setting deinterlace property")
        del_filter_if_present(pullup_label)
        mp.set_property("deinterlace","yes")
        stop_detect()
    end
end

local function start_detect()
    -- exit if detection is already in progress
    if timer then
        mp.msg.warn("already detecting!")
        return
    end

    -- Snapshot only once per file: a second Ctrl+D after a verdict
    -- must not save the verdict-imposed value as the "original".
    if previous_deinterlace == nil then previous_deinterlace = mp.get_property("deinterlace") end
    mp.set_property("deinterlace","no")
    del_filter_if_present(pullup_label)
    del_filter_if_present(dominance_label)
    del_filter_if_present(detect_label)
    del_filter_if_present(ivtc_detect_label)

    -- insert the detection filters
    if not (add_vf(detect_label, 'idet') and
            add_vf(dominance_label, 'setfield=mode=auto') and
            add_vf(pullup_label, 'lavfi-pullup') and
            add_vf(ivtc_detect_label, 'idet')) then
        mp.msg.error("failed to insert detection filters")
        abort_detect()
        return
    end

    -- wait to gather data
    timer = mp.add_timeout(detect_seconds, select_filter)
end

mp.add_key_binding("ctrl+d", script_name, start_detect)

-- A verdict (pullup / deinterlace=yes) is for THIS file only, and a
-- pending detection must not judge the next file with this file's
-- frames: reset everything when the file ends.
mp.register_event("end-file", function()
    if timer then
        pcall(function() timer:kill() end)
        timer = nil
    end
    abort_detect()
end)
