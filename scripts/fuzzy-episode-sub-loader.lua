-- fuzzy-episode-sub-loader.lua
-- Automatically loads subtitles from the same directory if they match the episode number.

local utils = require 'mp.utils'
local msg = require 'mp.msg'
local opt = require 'mp.options'

local o = {
    enabled = true,
    extensions = "srt,ass,ssa,sub,sup,vtt",
}

opt.read_options(o, "fuzzy_sub_loader")

-- Build extension table from comma-separated option string
local function get_extension_table()
    local t = {}
    for ext in o.extensions:gmatch("[^,]+") do
        t[ext:lower():gsub("^%s*(.-)%s*$", "%1")] = true
    end
    return t
end

-- Numbers that look like episodes but aren't (resolutions, common bitrates, etc.)
local false_positives = {
    [480] = true, [576] = true, [720] = true, [1080] = true, [1440] = true,
    [2160] = true, [4320] = true,  -- resolutions
    [264] = true, [265] = true,     -- h264, h265/x264, x265
}

-- Reject year-like numbers (1900-2099)
local function is_year(n)
    return n >= 1900 and n <= 2099
end

local function get_episode_num(filename)
    -- Strip the file extension before matching
    local name = filename:match("^(.+)%.[^.]+$") or filename

    -- Ordered by specificity — most reliable patterns first
    -- Includes support for release version tags like v2, v3 (e.g., "01v2", "E05v2")
    local patterns = {
        "[Ss]%d+[Ee](%d+)",                       -- S02E05 → 05
        "[Ee][Pp]?(%d+)[vV]?%d*",                  -- E01, EP01, E01v2
        "%s+%-%s+0*(%d+)[vV]?%d*[^%dp]",           -- " - 01", " - 01v2" but not " - 1080p"
        "%s+%-%s+0*(%d+)[vV]?%d*$",                -- " - 01" or " - 01v2" at end of name
        "%-%s*0*(%d+)[vV]?%d*[^%dp%.]",            -- "-01x", "-01v2" but not "-1080p"
        "_0*(%d+)[vV]?%d*[^%dp]",                  -- "_01", "_01v2" but not "_1080p"
    }

    for _, pat in ipairs(patterns) do
        local ep = string.match(name, pat)
        if ep then
            local n = tonumber(ep)
            if n and not false_positives[n] and not is_year(n) then
                return n
            end
        end
    end

    return nil
end

-- Build a set of subtitle file paths already loaded in the current track list
local function get_loaded_sub_paths()
    local loaded = {}
    local tracks = mp.get_property_native("track-list", {})
    for _, track in ipairs(tracks) do
        if track.type == "sub" and track["external-filename"] then
            loaded[track["external-filename"]] = true
        end
    end
    return loaded
end

local function load_matching_subs()
    if not o.enabled then return end

    local path = mp.get_property("path")
    if not path or path:find("^%w+://") then return end -- Skip URLs

    local dir, filename = utils.split_path(path)
    local ep_num = get_episode_num(filename)
    if not ep_num then
        msg.info("Could not extract episode number from: " .. filename)
        return
    end

    msg.info("Searching subtitles for episode number: " .. ep_num)

    local search_dirs = { dir }
    -- Read paths configured in sub-file-paths (e.g. sub, subs, subtitles)
    local sub_paths = mp.get_property_native("sub-file-paths") or {}
    for _, sub_dir in ipairs(sub_paths) do
        local abs_sub_dir = utils.join_path(dir, sub_dir)
        table.insert(search_dirs, abs_sub_dir)
    end

    local sub_extensions = get_extension_table()
    local loaded_subs = get_loaded_sub_paths()
    local loaded_count = 0

    for _, search_dir in ipairs(search_dirs) do
        local files = utils.readdir(search_dir, "files")
        if files then
            for _, file in ipairs(files) do
                local ext = string.match(file, "%.([^.]+)$")
                if ext and sub_extensions[ext:lower()] then
                    local sub_ep = get_episode_num(file)
                    if sub_ep == ep_num then
                        if file ~= filename then
                            local full_path = utils.join_path(search_dir, file)
                            -- Skip if this subtitle is already loaded
                            if not loaded_subs[full_path] then
                                msg.info("Found matching subtitle: " .. file)
                                mp.commandv("sub-add", full_path, "auto")
                                loaded_count = loaded_count + 1
                            else
                                msg.verbose("Skipping already loaded: " .. file)
                            end
                        end
                    end
                end
            end
        end
    end

    if loaded_count > 0 then
        msg.info("Successfully loaded " .. loaded_count .. " matching subtitle file(s)")
    end
end

mp.add_hook("on_load", 50, load_matching_subs)
