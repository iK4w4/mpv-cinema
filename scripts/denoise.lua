-- denoise.lua
-- Copyright (c) 2026 iK4w4 — MIT License (see LICENSE at the repo root).
--
-- Denoise toggle for mpv-cinema. Bound to `n` (see input.conf).
--
-- The problem it fixes: `n` used to be `cycle-values glsl-shaders
-- <nlmeans HQ> <nlmeans L_HQ> ""`, which REPLACED the whole shader
-- chain. Pressing `n` with an upscaler profile active (Ctrl+1..4)
-- silently threw the upscaler away, and pressing `n` again could
-- not bring it back — you had to re-apply the profile by hand.
-- Denoise and upscale are complementary: nlmeans cleans noise
-- first, the upscaler sharpens after. This script cycles
-- off -> HQ -> Light -> off, inserting the nlmeans shader at the
-- FRONT of whatever chain is already active and leaving the rest
-- untouched, so an active upscaler survives the toggle. Pressing
-- `n` through to off restores the chain exactly as it was.
--
-- Keys (see input.conf): n cycles denoise. The `#!` menu comment
-- on the binding keeps it listed under Video > Shaders > Denoise.
--
-- The two shaders are options, not hardcoded: see
-- script-opts/denoise.conf. Defaults are the bundled nlmeans
-- shaders; a user can point each mode at a different denoise
-- shader without editing this file. Detection below matches
-- against the CONFIGURED shader basenames, so a custom shader
-- is still recognised, stripped and restored like the bundled
-- ones. An empty option falls back to its bundled default.

local mp = require 'mp'
local options = require 'mp.options'

local opts = {
    hq_shader = "~~/shaders/nlmeans_HQ.glsl",
    light_shader = "~~/shaders/nlmeans_L_HQ.glsl",
}
options.read_options(opts, "denoise")
if opts.hq_shader == "" then opts.hq_shader = "~~/shaders/nlmeans_HQ.glsl" end
if opts.light_shader == "" then opts.light_shader = "~~/shaders/nlmeans_L_HQ.glsl" end

local SHADERS = {
    opts.hq_shader,
    opts.light_shader,
}
local NAMES = { "HQ", "Light" }

local function shader_base(entry)
    return entry:match("([^/\\]+)$") or entry
end

local function is_nlmeans(entry)
    local base = shader_base(entry)
    return base == shader_base(opts.hq_shader)
        or base == shader_base(opts.light_shader)
end

local function strip_nlmeans(parts)
    local kept = {}
    for _, p in ipairs(parts) do
        if not is_nlmeans(p) then kept[#kept + 1] = p end
    end
    return kept
end

-- 0 = off, 1 = HQ, 2 = Light. First nlmeans entry in the chain wins;
-- a chain should only ever hold one, since this script is the only
-- writer, but a hand-edited chain with two is still read sanely.
local function current_mode(parts)
    for _, p in ipairs(parts) do
        local base = shader_base(p)
        if base == shader_base(opts.hq_shader) then return 1 end
        if base == shader_base(opts.light_shader) then return 2 end
    end
    return 0
end

local function cycle_denoise()
    -- glsl-shaders is a list option: read/write it natively as
    -- a table, never split/join on ";" (a path may contain one).
    local parts = mp.get_property_native("glsl-shaders") or {}
    local mode = current_mode(parts)
    local kept = strip_nlmeans(parts)
    local next_mode = (mode + 1) % 3 -- 0 -> 1 -> 2 -> 0
    local new_parts = {}
    if next_mode > 0 then
        -- Denoise first in the chain: clean the noise, then upscale.
        new_parts[1] = SHADERS[next_mode]
        for _, p in ipairs(kept) do
            new_parts[#new_parts + 1] = p
        end
    else
        new_parts = kept
    end
    mp.set_property_native("glsl-shaders", new_parts)
    local label = next_mode == 0 and "off" or NAMES[next_mode]
    mp.osd_message("Denoise: " .. label, 3)
end

mp.add_key_binding("n", "cycle-denoise", cycle_denoise)
mp.register_script_message("cycle-denoise", cycle_denoise)
