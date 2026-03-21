-- Profile Tracker Script
-- Purpose: Centralized profile state management for mpv
-- 
-- This script maintains the current profile state (name and source) in user-data properties,
-- allowing other scripts and input.conf to query the active profile. It also handles OSD
-- display for profile changes with configurable duration.
--
-- Features:
--   - Tracks manual and auto profile changes
--   - Provides user-data/current-profile and user-data/current-profile-source properties
--   - Displays OSD notifications with auto-fading (1500ms default)
--   - Smart duration detection: > 100 = milliseconds, ≤ 100 = seconds
--   - Silent mode to prevent duplicate OSD popups from auto_profiles.lua
--
-- Script Messages:
--   "set" <name> <source> <mode> [duration]     - Set profile with optional OSD
--   "clear" <source> [mode]                      - Clear profile to "unknown"
--   "show" [duration]                            - Display current profile
--
-- User-data Properties:
--   user-data/current-profile        - Active profile name (or "unknown")
--   user-data/current-profile-source - Profile source: "manual", "auto", "startup", "unknown"

local mp = require('mp')
local DEFAULT_DURATION = 1500  -- milliseconds

local function normalize_duration(duration)
    -- Auto-detect duration unit: if > 100, treat as milliseconds; otherwise seconds
    -- Allows flexibility: script parameters use milliseconds, show-text uses seconds
    local dur = tonumber(duration) or DEFAULT_DURATION
    if dur > 100 then
        dur = dur / 1000
    end
    return dur
end

local function show_profile_message(profile_name, profile_source, duration)
    -- Display OSD notification with profile name and source
    -- Duration auto-converts milliseconds to seconds for mp.osd_message()
    local dur = normalize_duration(duration)
    mp.osd_message(string.format("Current Profile: %s (%s)", profile_name, profile_source), dur)
end

local function set_profile(name, source, mode, duration)
    -- Set current profile in user-data properties and optionally display OSD
    -- name: profile name (or "unknown" if nil)
    -- source: profile source ("manual", "auto", "startup", "unknown")
    -- mode: "silent" to suppress OSD, anything else shows OSD
    -- duration: display duration (auto-converts ms to seconds)
    mp.set_property_native("user-data/current-profile", name or "unknown")
    mp.set_property_native("user-data/current-profile-source", source or "manual")

    if mode ~= "silent" then
        show_profile_message(name or "unknown", source or "manual", duration)
    end
end

local function clear_profile(source, mode)
    -- Clear profile to "unknown" state
    -- source: reason for clearing ("auto-restore", "unknown", etc.)
    -- mode: "silent" to suppress OSD
    mp.set_property_native("user-data/current-profile", "unknown")
    mp.set_property_native("user-data/current-profile-source", source or "unknown")

    if mode ~= "silent" then
        show_profile_message("unknown", source or "unknown", DEFAULT_DURATION)
    end
end

local function show_profile(duration)
    -- Display current profile state via OSD
    local profile_name = mp.get_property("user-data/current-profile", "unknown")
    local profile_source = mp.get_property("user-data/current-profile-source", "unknown")
    show_profile_message(profile_name, profile_source, duration)
end

-- Script message handlers for input.conf hotkeys and auto_profiles.lua notifications

mp.register_script_message("set", function(name, source, mode, duration)
    -- Called by input.conf hotkeys: script-message-to profile_tracker set <name> <source> [duration]
    set_profile(name, source, mode, duration)
end)

mp.register_script_message("clear", function(source, mode)
    -- Called by auto_profiles.lua on profile restore
    clear_profile(source, mode)
end)

mp.register_script_message("show", function(duration)
    -- Called by input.conf hotkey Ctrl+P: script-message-to profile_tracker show [duration]
    show_profile(duration)
end)

-- Initialize after auto_profiles has evaluated and applied profiles
-- Run at lower priority (50) so auto_profiles (priority 5) completes first
mp.add_hook("on_before_start_file", 50, function()
    local current = mp.get_property("user-data/current-profile", "")
    -- Only initialize if profile hasn't been set by auto_profiles yet
    if current == "" then
        -- Fall back to the default profile from mpv.conf
        set_profile("Anime-ArtCNN_C4F32", "startup", "silent")
    end
end)
