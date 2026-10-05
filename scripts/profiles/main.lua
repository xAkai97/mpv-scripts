-- Main entry point for profiles script package
-- Loads auto_profiles.lua and profile_tracker.lua

local source = debug.getinfo(1, "S").source
local script_dir = source:sub(2):match("^(.*[\\/])") or ""

local msg = require 'mp.msg'

local function safe_load(path)
    local ok, err = pcall(dofile, path)
    if not ok then
        msg.error("Failed to load " .. path .. ": " .. tostring(err))
    end
end

-- Load profile tracker first (lower priority initialization)
safe_load(script_dir .. "profile_tracker.lua")

-- Load auto profiles (higher priority, evaluates conditions first)
safe_load(script_dir .. "auto_profiles.lua")
