-- wave.lua
-- Copyright (c) 2026 iK4w4 — MIT License (see LICENSE at the repo root).
--
-- Speech waveform track for mpv + uosc.
--
-- Builds a whole-file waveform on file load and draws it as a
-- track above the uosc controls, on the same time axis as the
-- timeline. Cyan = speech, grey = silence. No key press and no
-- menu entry are needed: open a file and the track appears.
--
-- Layout (uosc 5.13, values from script-opts/uosc.conf):
--   window_border=1, timeline_size=36, timeline_border=1,
--   controls_size=32, controls_margin=8, scale_fullscreen=1.2
--   timeline_top = H - 1 - 36*scale - 1*scale
--   controls_top = timeline_top - 8*scale - 32*scale
-- The track sits above the controls (bottom = controls_top).
-- It stays visible when uosc fades, so speech stays readable.
--
-- Renderer: BGRA bitmap via overlay-add (id 43; thumbfast uses
-- 42). No ASS overlay, no video filter: video-filter coordinates
-- are video-frame coordinates and cannot align with the OSD
-- timeline under letterboxing.
--
-- Peaks are decoded once per file (ffmpeg if available, otherwise
-- mpv itself), cached under cache/waveforms/, and normalised by
-- the 95th percentile of the non-zero bars, so a single loud
-- spike does not push all speech below the threshold.
-- Local files only; streams are refused.
--
-- Keys (see input.conf): w/W hide/show, Alt+RIGHT/LEFT jump to
-- the next / previous speech segment.

local mp = require 'mp'
local utils = require 'mp.utils'
local options = require 'mp.options'

local opts = {
    height = 48,
    speech_threshold = 0.12,
    min_run_bars = 2,
    sample_rate = 8000,
}
options.read_options(opts, "wave")
-- Clamp options to sane ranges.
if opts.height < 16 then opts.height = 16 end
if opts.height > 128 then opts.height = 128 end
if opts.speech_threshold < 0.01 then opts.speech_threshold = 0.01 end
if opts.speech_threshold > 0.9 then opts.speech_threshold = 0.9 end
if opts.sample_rate < 4000 then opts.sample_rate = 4000 end
if opts.sample_rate > 16000 then opts.sample_rate = 16000 end
if opts.min_run_bars < 1 then opts.min_run_bars = 1 end
if opts.min_run_bars > 100 then opts.min_run_bars = 100 end
-- Integer options: a fractional sample_rate would reach ffmpeg
-- as "-ar 8000.5" and fail every decode.
opts.height = math.floor(opts.height)
opts.sample_rate = math.floor(opts.sample_rate)
opts.min_run_bars = math.floor(opts.min_run_bars)

local OVERLAY_ID = 43
local WINDOW_BORDER = 1
local TIMELINE_SIZE = 36
local TIMELINE_BORDER = 1
local CONTROLS_SIZE = 32
local CONTROLS_MARGIN = 8
local SCALE_FULLSCREEN = 1.2 -- must match uosc.conf scale_fullscreen

local state = {
    visible = false,
    peaks = nil,
    segments = nil,
    path = nil,
    duration = nil,
    aid = nil,
    bgra_file = nil,
    shown_loaded_once = false,
    building = false,
    pending_toggle = false,
    user_hidden = false,
    want_visible = false,
    ext_id = nil,
    load_timer = nil,
    redraw_timer = nil,
    last_draw_key = nil,
    last_bgra = nil,
    cache_ok = false,
}

local function osd(msg, dur)
    mp.osd_message(msg, dur or 5)
end

-- The script-directory API is nil for single-file scripts, so
-- every path is derived from the config root (~~/) instead.
local function config_dir()
    return mp.command_native({"expand-path", "~~/"})
end

local function cache_dir()
    return mp.command_native({"expand-path", "~~/cache/waveforms"})
end

local function ensure_dir_once(path)
    local is_windows = package.config:sub(1, 1) == "\\"
    if is_windows then
        path = path:gsub("/", "\\")
        os.execute('mkdir "' .. path .. '" 2>nul')
    else
        os.execute('mkdir -p "' .. path .. '"')
    end
    -- verify it exists / is writable, once, at load
    local test = io.open(utils.join_path(path, ".write-test"), "w")
    if test then test:close() os.remove(utils.join_path(path, ".write-test")) state.cache_ok = true
    else state.cache_ok = false end
end
ensure_dir_once(cache_dir())

local function write_error(msg)
    local f = io.open(utils.join_path(cache_dir(), "last-error.txt"), "w")
    if f then f:write(msg) f:close() end
end

local function current_aid()
    return mp.get_property_native("aid")
end

-- The selected track may be an external audio file (audio-file-auto
-- is fuzzy in mpv.conf, or --audio-file). Its ff-index counts streams
-- inside THAT file, so decoding the main file would map the wrong
-- stream or fail, and the cache key must name it or swapping the
-- external file would reuse the old peaks.
local function external_audio_path(path, aid)
    local tracks = mp.get_property_native("track-list")
    if not tracks or not aid then return nil end
    for _, tr in ipairs(tracks) do
        if tr.type == "audio" and tr.id == aid and tr.external then
            local ext = tr["external-filename"]
            if not ext or ext == "" then return nil end
            -- Drive paths (incl. drive-relative), rooted paths,
            -- UNC and URLs are already usable as-is; only a plain
            -- relative name is resolved against the video folder.
            local is_abs = ext:match("^%a:") or ext:sub(1, 1) == "/"
                or ext:sub(1, 2) == "\\\\" or ext:match("^%a[%w.+-]*://")
            if not is_abs and path then
                local dir = path:match("^(.*[/\\])[^/\\]*$")
                if dir then ext = dir .. ext end
            end
            return ext
        end
    end
    return nil
end

-- Identity of the external file itself: replacing it at the same
-- path must not reuse the old peaks (size+mtime from mp.utils).
local function external_id(path, aid)
    local ext = external_audio_path(path, aid)
    if not ext then return nil end
    local info = utils.file_info(ext)
    if not info then return ext .. "|?" end
    return ext .. "|" .. tostring(info.size or 0) .. "|" .. tostring(info.mtime or 0)
end

local function hash_path(path, size, duration, aid)
    -- Two independent 32-bit hashes: a single djb2 collides often
    -- enough across a big library to silently show another file's
    -- waveform (the bar-count check cannot tell them apart).
    local h1, h2 = 5381, 52711
    local s = path .. "|" .. tostring(size or 0) .. "|" .. string.format("%.3f", duration or 0) .. "|" .. tostring(aid or 0)
    local external = external_id(path, aid)
    if external then s = s .. "|" .. external end
    for i = 1, #s do
        local b = string.byte(s, i)
        h1 = ((h1 * 33) + b) % 4294967296
        h2 = ((h2 * 131) + b) % 4294967296
    end
    return string.format("%08x%08x", h1, h2)
end

local function find_exe(basename)
    local dir = config_dir()
    local is_windows = package.config:sub(1, 1) == "\\"
    local ext = ""
    if is_windows then ext = ".exe" end
    local candidates = {}
    -- ffmpeg lives next to mpv.exe, one level above the config
    -- folder (portable_config/../ffmpeg.exe).
    candidates[#candidates + 1] = utils.join_path(dir, "../" .. basename .. ext)
    if is_windows and basename == "ffmpeg" then
        candidates[#candidates + 1] = "C:\\ffmpeg\\bin\\ffmpeg.exe"
    end
    for _, c in ipairs(candidates) do
        local f = io.open(c, "rb")
        if f then f:close() return c end
    end
    return basename .. ext
end

local function compute_segments(peaks, duration, threshold, min_run)
    local segments = {}
    local n = #peaks
    if n == 0 or not duration or duration <= 0 then return segments end
    local sec_per_bar = duration / n
    local in_speech = false
    local run_start = 0
    local run_len = 0
    local function flush(end_bar)
        if run_len >= min_run then
            segments[#segments + 1] = {
                start = (run_start - 1) * sec_per_bar,
                ["end"] = end_bar * sec_per_bar,
            }
        end
    end
    for i = 1, n do
        local is_speech = peaks[i] >= threshold
        if is_speech and not in_speech then
            in_speech = true
            run_start = i
            run_len = 1
        elseif is_speech and in_speech then
            run_len = run_len + 1
        elseif not is_speech and in_speech then
            flush(i - 1)
            in_speech = false
            run_len = 0
        end
    end
    if in_speech then flush(n) end
    return segments
end

local function bar_count_for(duration)
    return math.max(100, math.floor(duration / 0.15))
end

local function peaks_from_raw(data, duration)
    local total_samples = math.floor(#data / 2)
    if total_samples == 0 then return nil end
    local bar_count = bar_count_for(duration)
    -- Bars span the EXPECTED audio (duration * sample rate), not
    -- the decoded total: when the audio ends well before the
    -- video, the tail bars read past the data and stay silence
    -- instead of stretching the short audio over the whole track.
    local samples_per_bar = math.max(1,
        math.floor(duration * opts.sample_rate / bar_count))
    local peaks = {}
    for b = 1, bar_count do
        local maxv = 0
        local start_s = (b - 1) * samples_per_bar
        for s = 0, samples_per_bar - 1, 4 do
            local idx = (start_s + s) * 2 + 1
            if idx + 1 > #data then break end
            local lo = string.byte(data, idx)
            local hi = string.byte(data, idx + 1)
            local v = lo + hi * 256
            if v >= 32768 then v = v - 65536 end
            if v < 0 then v = -v end
            if v > maxv then maxv = v end
        end
        peaks[b] = maxv
    end
    -- Normalise by the 95th percentile of the non-zero bars,
    -- not by the global maximum. A single full-scale spike is
    -- one bar out of many non-zero bars; the 95th percentile of
    -- that set is the speech level, the spike is ignored.
    local nz = {}
    for _, p in ipairs(peaks) do if p > 0 then nz[#nz + 1] = p end end
    if #nz == 0 then return nil end
    table.sort(nz)
    local denom = nz[math.max(1, math.floor(0.95 * #nz))]
    if denom <= 0 then return nil end
    for i = 1, #peaks do
        peaks[i] = math.min(peaks[i] / denom, 1.0)
    end
    return peaks
end

local function ffmpeg_map_arg(aid)
    -- Map the selected audio track, not ffmpeg's default pick.
    local tracks = mp.get_property_native("track-list")
    if not tracks or not aid then return nil end
    for _, tr in ipairs(tracks) do
        if tr.type == "audio" and tr.id == aid and tr["ff-index"] then
            return "0:" .. tostring(tr["ff-index"])
        end
    end
    return nil
end

local function decode_with_ffmpeg(path, raw_file, aid)
    local ffmpeg = find_exe("ffmpeg")
    path = external_audio_path(path, aid) or path
    local args = { ffmpeg, "-nostdin", "-v", "error", "-y", "-i", path }
    local map = ffmpeg_map_arg(aid)
    if map then args[#args + 1] = "-map" args[#args + 1] = map end
    args[#args + 1] = "-vn" args[#args + 1] = "-ac" args[#args + 1] = "1"
    args[#args + 1] = "-ar" args[#args + 1] = tostring(opts.sample_rate)
    args[#args + 1] = "-f" args[#args + 1] = "s16le"
    args[#args + 1] = "-acodec" args[#args + 1] = "pcm_s16le"
    args[#args + 1] = raw_file
    local res = utils.subprocess({
        args = args,
        cancellable = true,
    })
    if res.status == 0 then return true, "ffmpeg" end
    return false, string.format("ffmpeg %s status %s error %s stderr %s",
        tostring(ffmpeg), tostring(res.status), tostring(res.error), tostring(res.stderr))
end

local function decode_with_mpv(path, raw_file, aid)
    local mpv = find_exe("mpv")
    local args = {
        mpv, "--no-config", "--load-scripts=no",
        "--no-video", "--no-sub", "--no-osc", "--really-quiet",
        "--o=" .. raw_file, "--of=rawaudio", "--oac=pcm_s16le",
        "--ovc=no", "--audio-channels=1",
        "--audio-samplerate=" .. tostring(opts.sample_rate),
    }
    -- External track: decode that file directly. Reusing the
    -- original aid with only one --audio-file loaded selects the
    -- wrong (or no) stream when several external files were
    -- auto-loaded; in the helper the external file's own first
    -- audio stream is the selected one (ff-index via --aid is
    -- not portable, so pick by src-id when present).
    local external = external_audio_path(path, aid)
    if external then
        -- In the helper, aid counts the external file's own audio
        -- streams in order, so pick the selected stream by its
        -- position among that file's audio tracks (aid=auto would
        -- take the first stream of a multi-track external file).
        local ordinal, seen = nil, 0
        for _, tr in ipairs(mp.get_property_native("track-list") or {}) do
            if tr.type == "audio" and tr.external
                and tr["external-filename"] then
                local same = external_audio_path(path, tr.id) == external
                if same then
                    seen = seen + 1
                    if tr.id == aid then ordinal = seen end
                end
            end
        end
        args[#args + 1] = ordinal and ("--aid=" .. ordinal) or "--aid=auto"
        args[#args + 1] = "--"
        args[#args + 1] = external
    else
        args[#args + 1] = aid and ("--aid=" .. tostring(aid)) or "--aid=auto"
        args[#args + 1] = "--"
        args[#args + 1] = path
    end
    local res = utils.subprocess({
        args = args,
        cancellable = true,
    })
    if res.status == 0 then return true, "mpv" end
    return false, string.format("mpv %s status %s error %s stderr %s",
        tostring(mpv), tostring(res.status), tostring(res.error), tostring(res.stderr))
end

local function try_load_cache(path, duration, file_size, aid)
    if not state.cache_ok then
        osd("Wave timeline: cache dir not writable, see cache/waveforms/last-error.txt", 5)
        write_error("cache dir not writable: " .. cache_dir() .. "\n")
        return false
    end
    local key = hash_path(path, file_size, duration, aid)
    local cf = io.open(utils.join_path(cache_dir(), key .. ".txt"), "r")
    if not cf then return false end
    local content = cf:read("*a")
    cf:close()
    -- Cache format: first line "v2 <bar_count>", then peaks.
    -- (v1 stretched short audio; old caches are rebuilt.)
    local header_count = content:match("^v2%s+(%d+)")
    if not header_count then return false end
    local expected = bar_count_for(duration)
    if tonumber(header_count) ~= expected then return false end
    local peaks = {}
    local body = content:match("\n(.*)$") or ""
    for num in body:gmatch("([0-9]+%.?[0-9]*)") do
        peaks[#peaks + 1] = tonumber(num) or 0
    end
    if #peaks ~= expected then return false end
    local max_peak = 0
    for _, p in ipairs(peaks) do if p > max_peak then max_peak = p end end
    if max_peak <= 0 then return false end
    state.peaks = peaks
    state.segments = compute_segments(peaks, duration, opts.speech_threshold, opts.min_run_bars)
    state.path = path
    state.duration = duration
    state.aid = aid
    state.ext = external_audio_path(path, aid)
    state.ext_id = external_id(path, aid)
    state.decoder_used = "cache"
    return true
end

local function load_or_build()
    local path = mp.get_property("path")
    if not path then
        osd("Wave timeline: no file loaded", 5)
        write_error("load_or_build: no path\n")
        return false
    end
    if path:match("://") and not path:match("^file://") then
        osd("Wave timeline: local files only", 5)
        return false
    end
    if current_aid() == false then
        osd("Wave timeline: no audio track selected", 5)
        return false
    end
    local duration = mp.get_property_native("duration")
    local file_size = mp.get_property_native("file-size")
    local aid = current_aid()
    if not duration or duration <= 0 then
        -- duration not known yet; caller retries once it is observed.
        return false
    end
    if state.path == path and state.peaks and state.aid == aid
        and state.ext_id == external_id(path, aid) then return true end
    if try_load_cache(path, duration, file_size, aid) then return true end
    local key = hash_path(path, file_size, duration, aid)
    local cache_file = utils.join_path(cache_dir(), key .. ".txt")
    osd("Wave timeline: building... (first time only)", 8)
    -- Per-process temp names: two mpv windows on the same file
    -- must not decode into / rename over each other's files.
    local pid = tostring(utils.getpid())
    local raw_file = utils.join_path(cache_dir(), key .. "." .. pid .. ".raw")
    -- Decoders return (true, name) or (false, error string).
    local ok, used = decode_with_ffmpeg(path, raw_file, aid)
    local err1, err2 = "", ""
    if not ok then
        err1 = used
        ok, used = decode_with_mpv(path, raw_file, aid)
        if not ok then err2 = used end
    end
    if not ok then
        write_error("ffmpeg: " .. tostring(err1) .. "\nmpv: " .. tostring(err2) .. "\nfile: " .. tostring(path) .. "\n")
        osd("Wave timeline: could not decode audio, see cache/waveforms/last-error.txt", 8)
        return false
    end
    local rf = io.open(raw_file, "rb")
    if not rf then
        write_error("could not open decoded raw file: " .. raw_file .. "\n")
        osd("Wave timeline: decode produced no audio file, see last-error.txt", 8)
        return false
    end
    local data = rf:read("*a")
    rf:close()
    os.remove(raw_file)
    -- Truncated-decode check. Expected bytes = duration * sr * 2.
    -- The low side is 50%, not 95%: the audio track often ends
    -- before the video (trailers, rips, a video-only tail), and
    -- the bars past the decoded audio read as silence anyway
    -- (peaks_from_raw stops at the end of the data), so the
    -- waveform stays right — grey where there is no audio.
    -- Only a decode that died far short of the file is a failure.
    local expected_bytes = duration * opts.sample_rate * 2
    -- No upper bound: an audio track longer than the video (external
    -- commentary, credits music) decodes past the duration and the
    -- extra samples are simply never drawn.
    if #data < 2 or (not external_audio_path(path, aid) and #data < expected_bytes * 0.5) then
        write_error(string.format("truncated decode: got %d bytes, expected %.0f (duration %.3f, sr %d)\nfile: %s\n",
            #data, expected_bytes, duration, opts.sample_rate, tostring(path)))
        osd("Wave timeline: decode was truncated, see cache/waveforms/last-error.txt", 8)
        return false
    end
    local peaks = peaks_from_raw(data, duration)
    if not peaks then
        osd("Wave timeline: audio is silent or has no audio", 8)
        return false
    end
    -- atomic cache write: temp file, then rename.
    local tmp_file = cache_file .. "." .. pid .. ".tmp"
    local out = io.open(tmp_file, "w")
    if not out then
        write_error("could not write cache file: " .. tmp_file .. "\n")
        osd("Wave timeline: could not save cache, see last-error.txt", 8)
    else
        local parts = {}
        for i = 1, #peaks do parts[i] = string.format("%.3f", peaks[i]) end
        local wok = out:write("v2 " .. tostring(#peaks) .. "\n" .. table.concat(parts, ","))
        local cok = out:close()
        if wok and cok then
            os.remove(cache_file)
            if not os.rename(tmp_file, cache_file) then
                write_error("could not rename cache into place: " .. cache_file .. "\n")
            end
        else
            os.remove(tmp_file)
            write_error("could not write cache file: " .. tmp_file .. "\n")
        end
    end
    state.peaks = peaks
    state.segments = compute_segments(peaks, duration, opts.speech_threshold, opts.min_run_bars)
    state.path = path
    state.duration = duration
    state.aid = aid
    state.ext = external_audio_path(path, aid)
    state.ext_id = external_id(path, aid)
    state.decoder_used = used
    return true
end

-- Geometry, from uosc 5.13.0 source (see header). scale is 1.0 windowed,
-- SCALE_FULLSCREEN when fullscreen/maximised. Returns x, w, top, h.
local function wave_geometry(osd_w, osd_h)
    local fullscreen = mp.get_property_native("fullscreen")
    local maximized = mp.get_property_native("window-maximized")
    local hidpi = mp.get_property_native("display-hidpi-scale") or 1.0
    local scale = ((fullscreen or maximized) and SCALE_FULLSCREEN or 1.0) * hidpi
    local strip_x = math.floor(WINDOW_BORDER * scale)
    local strip_w = osd_w - 2 * math.floor(WINDOW_BORDER * scale)
    local timeline_top = osd_h - math.floor(WINDOW_BORDER * scale)
        - math.floor(TIMELINE_SIZE * scale) - math.floor(TIMELINE_BORDER * scale)
    local controls_top = timeline_top
        - math.floor(CONTROLS_MARGIN * scale) - math.floor(CONTROLS_SIZE * scale)
    local strip_h = math.floor(opts.height * scale)
    local strip_top = controls_top - strip_h
    if strip_top < 0 then strip_top = 0 end
    return strip_x, strip_w, strip_top, strip_h
end

local function draw_timeline_wave()
    if not state.visible or not state.peaks then return end
    local osd_w, osd_h = nil, nil
    local ok, w, h = pcall(mp.get_osd_size)
    if ok and w and h and w > 0 and h > 0 then
        osd_w, osd_h = w, h
    else
        osd_w = mp.get_property_native("osd-width")
        osd_h = mp.get_property_native("osd-height")
    end
    if not osd_w or not osd_h or osd_w <= 0 or osd_h <= 0 then
        state.visible = false
        osd("Wave timeline: no OSD size, see cache/waveforms/last-error.txt", 5)
        write_error("draw: no OSD size\n")
        return
    end
    local strip_x, strip_w, strip_top, strip_h = wave_geometry(osd_w, osd_h)
    local peaks = state.peaks
    local n = #peaks
    -- only rebuild the BGRA bytes when size or peaks changed
    local draw_key = string.format("%d|%d|%d|%d|%s|%s|%s", strip_x, strip_w, strip_top, strip_h, tostring(state.path), tostring(state.aid), tostring(state.ext_id))
    if draw_key == state.last_draw_key and state.last_bgra then
        mp.commandv("overlay-add", OVERLAY_ID, strip_x, strip_top, state.bgra_file, 0, "bgra", strip_w, strip_h, strip_w * 4)
        return
    end
    local centre = math.floor(strip_h / 2)
    local bg = string.char(0x14, 0x0F, 0x0B, 0xFF)
    local speech_c = string.char(0xEE, 0xD3, 0x22, 0xFF)
    local silence_c = string.char(0x40, 0x40, 0x40, 0xFF)
    local centre_c = string.char(0x80, 0x80, 0x80, 0xFF)
    -- Per-column peak / bar geometry / bar colour, computed ONCE.
    -- The peak for a column does not depend on the row, so scanning
    -- it inside the row loop repeated the same work strip_h times
    -- (~48x; Lua 5.4.6, 1920 wide, 2h movie, 48000 bars:
    -- 79 ms -> 12 ms per draw, byte-identical output).
    local cols = {}
    for x = 0, strip_w - 1 do
        local peak = 0
        if n > strip_w then
            local start_idx = math.floor(x / strip_w * n) + 1
            local end_idx = math.floor((x + 1) / strip_w * n)
            if end_idx < start_idx then end_idx = start_idx end
            for i = start_idx, end_idx do
                local p = peaks[i] or 0
                if p > peak then peak = p end
            end
        else
            peak = peaks[math.floor(x / strip_w * n) + 1] or 0
        end
        local bar_h = peak * (strip_h - 4)
        local bar_col = nil
        if peak > 0.01 then
            if peak < opts.speech_threshold then
                bar_col = silence_c
            else
                bar_col = speech_c
            end
        end
        cols[x + 1] = { top = centre - bar_h / 2, bottom = centre + bar_h / 2, col = bar_col }
    end
    local rows = {}
    for y = 0, strip_h - 1 do
        local row_parts = {}
        for x = 0, strip_w - 1 do
            local c = cols[x + 1]
            local col = bg
            if y == centre then col = centre_c end
            if c.col and y >= c.top and y <= c.bottom then col = c.col end
            row_parts[#row_parts + 1] = col
        end
        rows[#rows + 1] = table.concat(row_parts, "")
    end
    local bgra_data = table.concat(rows, "")
    -- atomic write: temp file, then rename. Never truncate the file
    -- the overlay may still reference.
    local bgra_file = utils.join_path(cache_dir(), "wave_current." .. tostring(utils.getpid()) .. ".bgra")
    local tmp_file = bgra_file .. ".tmp"
    local f = io.open(tmp_file, "wb")
    if not f then
        state.visible = false
        osd("Wave timeline: could not write wave image, see last-error.txt", 5)
        write_error("draw: could not open temp BGRA file: " .. tmp_file .. "\n")
        return
    end
    local wok = f:write(bgra_data)
    local cok = f:close()
    os.remove(bgra_file)
    if not (wok and cok and os.rename(tmp_file, bgra_file)) then
        state.last_draw_key = nil
        os.remove(tmp_file)
        write_error("draw: could not write BGRA file: " .. bgra_file .. "\n")
        return
    end
    state.bgra_file = bgra_file
    state.last_draw_key = draw_key
    state.last_bgra = bgra_data
    mp.commandv("overlay-add", OVERLAY_ID, strip_x, strip_top, bgra_file, 0, "bgra", strip_w, strip_h, strip_w * 4)
end

local function hide_wave()
    state.visible = false
    state.want_visible = false
    mp.commandv("overlay-remove", OVERLAY_ID)
end

local function show_wave()
    if state.building then
        state.pending_toggle = true
        return
    end
    state.building = true
    state.want_visible = true
    local ok = load_or_build()
    state.building = false
    if ok then
        state.visible = true
        state.want_visible = true
        draw_timeline_wave()
        local n = state.segments and #state.segments or 0
        osd(string.format("Wave timeline on - %d talks, Alt+RIGHT/LEFT jump, w hides", n), 5)
    end
    -- a w press that arrived while building: honour it now.
    if state.pending_toggle then
        state.pending_toggle = false
        if state.visible then hide_wave() end
    end
end

local function toggle_wave()
    if state.visible then
        hide_wave()
        state.user_hidden = true
        osd("Wave timeline off - press w to show again", 3)
    else
        state.user_hidden = false
        show_wave()
    end
end

local function jump_speech(direction)
    if not state.segments then
        if state.building then osd("Wave timeline: still building...", 3) return end
        show_wave()
        if not state.segments then
            osd("Wave timeline: could not build wave, see last-error.txt", 5)
            return
        end
    end
    local pos = mp.get_property_native("time-pos") or 0
    local segs = state.segments or {}
    if #segs == 0 then osd("Wave timeline: no talks found", 5) return end
    if direction > 0 then
        for _, seg in ipairs(segs) do
            if seg.start > pos then
                mp.commandv("seek", math.max(0, seg.start - 0.1), "absolute")
                return
            end
        end
        osd("Wave timeline: no more talks after here", 5)
    else
        -- inside a talk: go to that talk's start, unless already
        -- within 0.5s of it, then go to the previous talk.
        for i = #segs, 1, -1 do
            local seg = segs[i]
            if pos >= seg.start and pos <= seg["end"] then
                if pos - seg.start > 0.5 then
                    mp.commandv("seek", math.max(0, seg.start - 0.1), "absolute")
                elseif i > 1 then
                    mp.commandv("seek", math.max(0, segs[i - 1].start - 0.1), "absolute")
                else
                    mp.commandv("seek", 0, "absolute")
                end
                return
            end
            if seg["end"] < pos then
                mp.commandv("seek", math.max(0, seg.start - 0.1), "absolute")
                return
            end
        end
        mp.commandv("seek", 0, "absolute")
    end
end

mp.add_key_binding("w", "toggle-wave", toggle_wave)
mp.add_key_binding("W", "toggle-wave", toggle_wave)
mp.add_key_binding("Alt+RIGHT", "next-speech", function() jump_speech(1) end)
mp.add_key_binding("Alt+LEFT", "prev-speech", function() jump_speech(-1) end)
mp.register_script_message("toggle-wave", toggle_wave)

local function cancel_load_timer()
    if state.load_timer then
        pcall(function() state.load_timer:kill() end)
        state.load_timer = nil
    end
end

mp.register_event("file-loaded", function()
    cancel_load_timer()
    hide_wave()
    state.peaks = nil
    state.segments = nil
    state.path = nil
    state.duration = nil
    state.aid = current_aid()
    state.ext = nil
    state.ext_id = nil
    state.last_draw_key = nil
    state.last_bgra = nil
    if state.user_hidden then return end
    state.load_timer = mp.add_timeout(0.5, function()
        state.load_timer = nil
        -- The user may have hidden (or already shown) the wave in
        -- the 0.5 s since file-loaded; do not override that.
        if state.user_hidden or state.visible then return end
        if not state.shown_loaded_once then
            state.shown_loaded_once = true
            osd("Wave timeline loaded - building in timeline", 3)
        end
        show_wave()
    end)
end)

mp.register_event("end-file", function()
    cancel_load_timer()
    hide_wave()
    state.peaks = nil
    state.segments = nil
    state.path = nil
    state.duration = nil
    state.aid = nil
    state.ext = nil
    state.ext_id = nil
    state.last_draw_key = nil
    state.last_bgra = nil
end)

-- duration may arrive after file-loaded; retry once if we had no
-- duration at first attempt and the user has not hidden the wave.
mp.observe_property("duration", "number", function(_, dur)
    if dur and dur > 0 and not state.peaks and not state.user_hidden and not state.building then
        local path = mp.get_property("path")
        if path and state.path ~= path then
            show_wave()
        end
    end
end)

-- audio track change invalidates the cache (hash includes aid).
mp.observe_property("aid", "native", function(_, aid)
    if state.path and state.aid ~= aid then
        local rebuild = (state.visible or state.want_visible) and not state.user_hidden
        -- Remove the old track's overlay first: if the new track
        -- has no audio or the rebuild fails, nothing stale stays.
        hide_wave()
        state.peaks = nil
        state.segments = nil
        state.aid = aid
        state.ext = nil
        state.ext_id = nil
        state.last_draw_key = nil
        state.last_bgra = nil
        if rebuild then show_wave() end
    end
end)

-- One resize observer, debounced 100ms. The full BGRA
-- rewrite used to run three times per resize.
mp.observe_property("osd-dimensions", "native", function()
    if state.redraw_timer then pcall(function() state.redraw_timer:kill() end) end
    state.redraw_timer = mp.add_timeout(0.1, function()
        state.redraw_timer = nil
        draw_timeline_wave()
    end)
end)
