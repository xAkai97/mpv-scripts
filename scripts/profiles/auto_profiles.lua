-- Auto Profiles Script
-- Purpose: Automatic profile selection based on video properties and filename patterns
--
-- This script evaluates condition-based profiles from mpv.conf and automatically applies
-- the appropriate profile when playing media. It integrates with profile_tracker.lua to
-- maintain consistent profile state display.
--
-- Features:
--   - Evaluates profile conditions on media load and property changes
--   - Shows OSD notifications for auto profile apply/restore events
--   - Toggleable on/off via Alt+a hotkey (stored in user-data/autoprofile-enabled)
--   - Notifies profile_tracker.lua of auto profile changes (in silent mode)
--   - Tracks dirty profiles and defers re-evaluation until idle state
--
-- Profile Conditions (in mpv.conf):
--   profile-cond=<lua_expression>  - Boolean condition using video properties
--   
-- Example conditions:
--   height <= 720                              - Resolution check
--   (filename or ""):lower():find("anime")    - Filename pattern matching
--   get("video-params/gamma", "") == "pq"     - HDR detection
--
-- Script Messages:
--   "toggle"                                   - Toggle auto profiles on/off, show status
--
-- User-data Properties:
--   user-data/autoprofile-enabled              - Boolean: auto profiles enabled state
--
-- Note: Anything declared as global is accessible by profile condition expressions.

local mp = require 'mp'
local msg = require 'mp.msg'

local profiles = {}
local watched_properties = {}       -- indexed by property name (used as a set)
local cached_properties = {}        -- property name -> last known raw value
local properties_to_profiles = {}   -- property name -> set of profiles using it
local have_dirty_profiles = false   -- at least one profile is marked dirty
local pending_hooks = {}            -- as set (keys only, meaningless values)
local auto_profiles_enabled = true  -- toggle state
local reapply_in_progress = false   -- true only while manual reapply-auto-profiles is evaluating

local function show_auto_profile_message(action, name)
    -- Display OSD notification for auto profile events (apply/restore)
    if action == "applied" then
        mp.commandv("show-text", string.format("Auto Profile: %s", name), "1500")
    else
        mp.commandv("show-text", string.format("Auto Profile %s: %s", action, name), "1500")
    end
end

local function disable_auto_profiles()
    if auto_profiles_enabled then
        auto_profiles_enabled = false
        mp.set_property_native("user-data/autoprofile-enabled", false)
        msg.info("Auto profiles disabled due to manual profile switch")
    end
end
_G.disable_auto_profiles = disable_auto_profiles

local function enable_auto_profiles()
    if not auto_profiles_enabled then
        auto_profiles_enabled = true
        mp.set_property_native("user-data/autoprofile-enabled", true)
        msg.info("Auto profiles enabled")
    end
end
_G.enable_auto_profiles = enable_auto_profiles

local function toggle_auto_profiles()
    -- Toggle auto profiles on/off and display status
    -- Stores state in user-data/autoprofile-enabled for persistence
    auto_profiles_enabled = not auto_profiles_enabled
    mp.set_property_native("user-data/autoprofile-enabled", auto_profiles_enabled)
    local status = auto_profiles_enabled and "ON" or "OFF"
    mp.commandv("show-text", string.format("Auto Profiles: %s", status), "1500")
end

local on_idle

local function reapply_auto_profiles()
    -- Automatically turn auto profiles back ON and re-evaluate all profiles
    enable_auto_profiles()

    reapply_in_progress = true
    if _G.clear_profile then
        _G.clear_profile("auto-reapply", "silent")
    else
        mp.commandv("script-message", "clear", "auto-reapply", "silent")
    end

    for _, profile in ipairs(profiles) do
        profile.previous_status = profile.status
        profile.status = nil
        profile.dirty = true
    end
    have_dirty_profiles = (#profiles > 0)

    mp.add_timeout(0, function()
        local ok, err = pcall(on_idle)
        reapply_in_progress = false
        if not ok then
            msg.error("Reapply failed: " .. tostring(err))
            return
        end
        mp.commandv("script-message", "show-profile")
    end)
end

local function notify_profile_tracker(action, name, mode)
    -- Notify profile_tracker of auto profile changes
    if action == "applied" then
        if _G.set_profile then
            _G.set_profile(name, "auto", mode or "")
        else
            mp.commandv("script-message", "set", name, "auto", mode or "")
        end
    elseif action == "restored" then
        if _G.clear_profile then
            _G.clear_profile("auto-restore", mode or "")
        else
            mp.commandv("script-message", "clear", "auto-restore", mode or "")
        end
    end
end

local current_profile = nil

local property_set = {}
for _, property in pairs(mp.get_property_native("property-list")) do
    property_set[property] = true
end

local function evaluate(profile)
    -- Evaluate a single profile condition and apply if status changed
    -- Skips evaluation if auto_profiles_enabled is false
    if not auto_profiles_enabled then
        return
    end
    
    msg.verbose("Re-evaluating Auto Profile " .. profile.name)

    current_profile = profile
    local status, res = pcall(profile.cond)
    current_profile = nil

    if not status then
        -- Errors are normal (e.g., properties unavailable during startup)
        msg.verbose("Profile condition error on evaluating: " .. res)
        res = false
    end
    res = not not res

    local previous_status = profile.status
    if previous_status == nil and reapply_in_progress then
        previous_status = profile.previous_status
    end

    if res ~= profile.status then
        if res == true then
            msg.info("Applying Auto Profile: " .. profile.name)
            mp.commandv("apply-profile", profile.name)
            show_auto_profile_message("applied", profile.name)
            -- Use silent to avoid duplicate OSD (auto_profiles already shows apply message)
            notify_profile_tracker("applied", profile.name, "silent")
        elseif previous_status == true and profile.has_restore_opt then
            msg.info("Restoring Profile: " .. profile.name)
            mp.commandv("apply-profile", profile.name, "restore")
            if reapply_in_progress then
                show_auto_profile_message("restored", profile.name)
            end
            -- Use silent on restore - show_auto_profile_message already shows it
            notify_profile_tracker("restored", profile.name, "silent")
        end
    end
    profile.status = res
    profile.previous_status = nil
    profile.dirty = false
end

local function on_property_change(name, val)
    -- Mark profiles as dirty when their properties change
    -- Defers re-evaluation until idle state to batch multiple changes
    cached_properties[name] = val
    local dependent_profiles = properties_to_profiles[name]
    if dependent_profiles then
        for profile, _ in pairs(dependent_profiles) do
            assert(profile.cond) 
            profile.dirty = true
            have_dirty_profiles = true
        end
    end
end

on_idle = function()
    -- Re-evaluate all dirty profiles when playback becomes idle
    -- Batches multiple property changes for efficiency
    if have_dirty_profiles then
        for _, profile in ipairs(profiles) do
            if profile.dirty then
                evaluate(profile)
            end
        end
    end
    have_dirty_profiles = false
    while true do
        local h = next(pending_hooks)
        if not h then
            break
        end
        pending_hooks[h] = nil
        h:cont()
    end
end

local function on_hook(h)
    h:defer()
    pending_hooks[h] = true
end

function get(name, default)
    -- Observe and cache a property, making it available to profile conditions
    -- Returns cached value or default (with proper error handling for missing properties)
    if not watched_properties[name] then
        watched_properties[name] = true
        local res, err = mp.get_property_native(name)
        if err == "property not found" and property_set[name:match("^([^/]+)")] == nil then
            msg.error("Property '" .. name .. "' was not found.")
            return default
        end
        cached_properties[name] = res
        mp.observe_property(name, "native", on_property_change)
    end

    if current_profile then
        local map = properties_to_profiles[name]
        if not map then
            map = {}
            properties_to_profiles[name] = map
        end
        map[current_profile] = true
    end
    local val = cached_properties[name]
    if val == nil then
        val = default
    end
    return val
end

local function magic_get(name)
    -- Convert snake_case to kebab-case and call get()
    -- Allows conditions to use underscore syntax: foo_bar -> foo-bar
    name = string.gsub(name, "_", "-")
    return get(name, nil)
end

local evil_magic = {}
setmetatable(evil_magic, {
    __index = function(_, key)
        -- Metamagic: condition expressions can access global vars and properties directly
        -- If name exists as global, return it; otherwise treat as property
        local v = _G[key]
        if type(v) ~= "nil" then
            return v
        end
        return magic_get(key)
    end,
})

p = {}
setmetatable(p, {
    __index = function(_, key)
        -- Alternative: use p.property_name syntax in conditions
        return magic_get(key)
    end,
})

local function compile_cond(name, s)
    -- Compile profile condition string into executable Lua function
    -- Conditions run with access to get() function and property values
    local code, chunkname = "return " .. s, "profile " .. name .. " condition"
    local chunk, err
    if setfenv then
        chunk, err = loadstring(code, chunkname)
        if chunk then
            setfenv(chunk, evil_magic)
        end
    else -- lua 5.2
        chunk, err = load(code, chunkname, "t", evil_magic)
    end
    if not chunk then
        msg.error("Profile '" .. name .. "' condition: " .. err)
        chunk = function() return false end
    end
    return chunk
end

local function load_profiles(profiles_property)
    -- Load all profiles with conditions from mpv.conf
    for _, v in ipairs(profiles_property) do
        local cond = v["profile-cond"]
        if cond and #cond > 0 then
            local profile = {
                name = v.name,
                cond = compile_cond(v.name, cond),
                status = nil,
                dirty = true,
                has_restore_opt = v["profile-restore"] and v["profile-restore"] ~= "default"
            }
            profiles[#profiles + 1] = profile
            have_dirty_profiles = true
        end
    end
end

mp.observe_property("profile-list", "native", function (_, profiles_property)
    -- Monitor profile list changes (e.g., on config reload) and re-initialize
    profiles = {}
    watched_properties = {}
    cached_properties = {}
    properties_to_profiles = {}
    mp.unobserve_property(on_property_change)

    load_profiles(profiles_property)

    if #profiles < 1 then
        msg.verbose("No conditional profiles found, idling")
        return
    end

    on_idle() -- re-evaluate all profiles immediately
end)

-- Register idle callback for batch profile evaluation
mp.register_idle(on_idle)

-- Add hooks at startup, file load, and pre-start to defer profile evaluation
for _, name in ipairs({"on_load", "on_preloaded", "on_before_start_file"}) do
    mp.add_hook(name, 5, on_hook)
end

-- Register script message handler for toggle command
mp.register_script_message("toggle", function()
    toggle_auto_profiles()
end)

-- Compatibility alias for broadcast usage
mp.register_script_message("toggle-auto-profiles", function()
    toggle_auto_profiles()
end)

mp.register_script_message("reapply-auto-profiles", function()
    reapply_auto_profiles()
end)
