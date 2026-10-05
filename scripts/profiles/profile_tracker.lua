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
--   - Displays OSD notifications (duration in milliseconds, 1500ms default)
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
    local dur = tonumber(duration) or DEFAULT_DURATION
    return dur / 1000
end

local function show_profile_message(profile_name, profile_source, duration)
    -- Display OSD notification with profile name and source
    local dur = normalize_duration(duration)
    mp.osd_message(string.format("Current Profile: %s (%s)", profile_name, profile_source), dur)
end

local function set_profile(name, source, mode, duration)
    -- Set current profile in user-data properties and optionally display OSD
    -- name: profile name (or "unknown" if nil)
    -- source: profile source ("manual", "auto", "startup", "unknown")
    -- mode: "silent" to suppress OSD, anything else shows OSD
    -- duration: display duration (in milliseconds)
    mp.set_property_native("user-data/current-profile", name or "unknown")
    mp.set_property_native("user-data/current-profile-source", source or "manual")

    -- Auto turn OFF auto profiles when user selects a profile manually
    if source == "manual" and _G.disable_auto_profiles then
        _G.disable_auto_profiles()
    end

    if mode ~= "silent" then
        show_profile_message(name or "unknown", source or "manual", duration)
    end
end

local function clear_profile(source, mode)
    -- Clear profile to "unknown" state
    set_profile("unknown", source or "unknown", mode)
end

local function show_profile(duration)
    -- Display current profile state via OSD
    local profile_name = mp.get_property("user-data/current-profile", "unknown")
    local profile_source = mp.get_property("user-data/current-profile-source", "unknown")
    show_profile_message(profile_name, profile_source, duration)
end

-- Export for auto_profiles.lua in the same script environment
_G.set_profile = set_profile
_G.clear_profile = clear_profile
_G.show_profile = show_profile

-- Script message handlers for input.conf hotkeys and auto_profiles.lua notifications
mp.register_script_message("set", function(name, source, mode, duration)
    set_profile(name, source, mode, duration)
end)

mp.register_script_message("clear", function(source, mode)
    clear_profile(source, mode)
end)

mp.register_script_message("show-profile", function(duration)
    show_profile(duration)
end)

-- Initialize after auto_profiles has evaluated and applied profiles
-- Run at lower priority (50) so auto_profiles (priority 5) completes first
mp.add_hook("on_before_start_file", 50, function()
    local current = mp.get_property("user-data/current-profile", "")
    -- Only initialize if profile hasn't been set by auto_profiles yet
    if current == "" or current == "unknown" then
        local def_profile = mp.get_property("options/profile")
        if not def_profile or def_profile == "" then
            def_profile = "default"
        end
        set_profile(def_profile, "startup", "silent")
    end
end)

