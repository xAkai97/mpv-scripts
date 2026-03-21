-- Main entry point for profiles script package
-- Loads auto_profiles.lua and profile_tracker.lua

local source = debug.getinfo(1, "S").source
local script_dir = source:sub(2):match("^(.*[\\/])") or ""

-- Load profile tracker first (lower priority initialization)
dofile(script_dir .. "profile_tracker.lua")

-- Load auto profiles (higher priority, evaluates conditions first)
dofile(script_dir .. "auto_profiles.lua")
