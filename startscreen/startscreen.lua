-- startscreen.lua (moved to top-level of startscreen)
-- Detect startup monitor and display a friendly display name using patterns
-- borrowed from display-name.lua and display-profiles.lua

local mp = require 'mp'
local msg = require 'mp.msg'
local utils_ok, utils = pcall(require, 'mp.utils')
if not utils_ok then utils = nil end
local opt_ok, options = pcall(require, 'mp.options')
if not opt_ok then options = nil end

local o = {
    preferred_display = "", -- exact mpv display id or substring of Monitor Name
    offset_x = 80,
    offset_y = 80,
    use_mpv_conf_fallback = true,
    cycle_key = 'Alt+F1',
    mmtool_path = '', -- optional full path to MultiMonitorTool.exe; empty = use PATH
}
if options then
    options.read_options(o, 'startscreen')
end

local DEFAULT_OSD_MS = 1500

local function is_windows()
    return package.config:sub(1,1) == '\\'
end

-- Map mpv display identifier -> friendly name (Windows via MultiMonitorTool)
local displays = {}

local function get_temp_file_name()
    local file = os.tmpname()
    if not is_windows() or not utils then return file end
    return utils.join_path(mp.command_native({name='expand-path', args={'~/AppData/Local/Temp'}}), file)
end

local function csv_iter(str)
    str = str:gsub('".-"', function(substr) return substr:gsub(', ', ' ') end)
    return string.gmatch(str, '[^,\n\r]+')
end

local function load_display_info()
    if not utils then
        msg.warn('startscreen: mp.utils unavailable; skipping MultiMonitorTool lookup')
        return false
    end
    local name = get_temp_file_name()
    local program = (o.mmtool_path and o.mmtool_path ~= '') and o.mmtool_path or 'MultiMonitorTool.exe'
    local cmd = mp.command_native({
        name = 'subprocess',
        playback_only = false,
        capture_stdout = true,
        args = {program, '/scomma', name}
    })
    mp.register_event('shutdown', function() pcall(os.remove, name) end)
    if cmd.status ~= 0 then
        msg.error('startscreen: failed to run MultiMonitorTool.exe. Status code:', cmd.status)
        return false
    end
    local f = io.open(name, 'r')
    if not f then
        msg.error('startscreen: failed to open temp file', name)
        return false
    end
    local header_str = f:read('*l')
    local headers = {}
    for header in csv_iter(header_str) do table.insert(headers, header) end
    for row in f:lines() do
        local i = 1
        local display = {}
        for cell in csv_iter(row) do
            display[headers[i]] = cell
            i = i + 1
        end
        if display.Name then
            displays[display.Name] = display
        end
    end
    f:close()
    return true
end

-- Observe mpv's display-names and set user-data/display_name to friendly name
mp.observe_property('display-names', 'native', function(_, display_names)
    if not display_names or #display_names < 1 then
        mp.set_property('user-data/display_name', '')
        return
    end
    local id = display_names[1]
    if not is_windows() then
        mp.set_property('user-data/display_name', id)
        return
    end
    if not displays[id] then
        load_display_info()
    end
    local name = 'unknown'
    if displays and displays[id] and displays[id]['Monitor Name'] then
        name = displays[id]['Monitor Name']
    elseif id then
        name = id
    end

    -- If a preferred display is set in startscreen.conf, try to use it
    if o.preferred_display and o.preferred_display ~= '' then
        local pref = o.preferred_display
        local found_id = nil
        for k, v in pairs(displays) do
            if k == pref or (v['Monitor Name'] and v['Monitor Name']:lower():find(pref:lower())) then
                found_id = k
                break
            end
        end
        if found_id then
            local d = displays[found_id]
            local left = tonumber(d['Left']) or tonumber(d['Left '])
            local top = tonumber(d['Top']) or tonumber(d['Top '])
            local friendly = d['Monitor Name'] or found_id
            if left and top then
                mp.set_property_native('window-x', left + (o.offset_x or 0))
                mp.set_property_native('window-y', top + (o.offset_y or 0))
                mp.set_property('user-data/display_name', friendly)
                mp.osd_message('Start Display: ' .. friendly .. ' (preferred)', DEFAULT_OSD_MS / 1000)
                return
            else
                mp.osd_message('startscreen: preferred display found but no coords; falling back', DEFAULT_OSD_MS / 1000)
            end
        else
            mp.osd_message('startscreen: preferred display not found; falling back', DEFAULT_OSD_MS / 1000)
        end
    end

    mp.set_property('user-data/display_name', name)
    mp.osd_message('Start Display: ' .. name, DEFAULT_OSD_MS / 1000)
end)

-- Cycle mpv between detected displays and show OSD
local function get_display_list()
    local names = mp.get_property_native('display-names') or {}
    if #names > 0 then return names end
    local list = {}
    for k, _ in pairs(displays) do table.insert(list, k) end
    return list
end

local function cycle_to_next_display()
    local list = get_display_list()
    if not list or #list == 0 then
        mp.osd_message('startscreen: no displays detected', DEFAULT_OSD_MS / 1000)
        return
    end
    local current = nil
    local dn = mp.get_property_native('display-names') or {}
    if dn and #dn > 0 then current = dn[1] end
    local idx = 1
    for i, id in ipairs(list) do
        if id == current then idx = i; break end
    end
    local next_idx = (idx % #list) + 1
    local next_id = list[next_idx]
    -- ensure display info loaded
    if not displays[next_id] then load_display_info() end
    local d = displays[next_id]
    local name = next_id
    local left, top
    if d then
        name = d['Monitor Name'] or next_id
        left = tonumber(d['Left']) or tonumber(d['Left '])
        top = tonumber(d['Top']) or tonumber(d['Top '])
    end
    if left and top then
        mp.set_property_native('window-x', left + (o.offset_x or 0))
        mp.set_property_native('window-y', top + (o.offset_y or 0))
        mp.set_property('user-data/display_name', name)
        mp.osd_message('Display: ' .. name, DEFAULT_OSD_MS / 1000)
    else
        -- fallback: just set user-data and show OSD
        mp.set_property('user-data/display_name', name)
        mp.osd_message('Display: ' .. name .. ' (no coords)', DEFAULT_OSD_MS / 1000)
    end
end

-- Register key binding (if configured)
if o.cycle_key and o.cycle_key ~= '' then
    local ok, err = pcall(function()
        mp.add_key_binding(o.cycle_key, 'startscreen-cycle', cycle_to_next_display)
    end)
    if not ok then msg.warn('startscreen: failed to bind cycle key: ' .. tostring(err)) end
end

-- also expose script-message
mp.register_script_message('startscreen-cycle', cycle_to_next_display)

-- Windows FFI-based cursor monitor detection to set window-x/window-y
if is_windows() then
    local ok, ffi = pcall(require, 'ffi')
    if ok and ffi then
        ffi.cdef[[
            typedef long LONG;
            typedef unsigned long DWORD;
            typedef void* HMONITOR;
            typedef struct { LONG x; LONG y; } POINT;
            typedef struct { LONG left; LONG top; LONG right; LONG bottom; } RECT;
            typedef struct { DWORD cbSize; RECT rcMonitor; RECT rcWork; DWORD dwFlags; } MONITORINFO;
            int GetCursorPos(POINT *lpPoint);
            HMONITOR MonitorFromPoint(POINT pt, DWORD dwFlags);
            int GetMonitorInfoA(HMONITOR hMonitor, MONITORINFO *lpmi);
        ]]
        local user32 = ffi.load('user32')
        local MONITOR_DEFAULTTONEAREST = 2
        local function detect_and_move()
            local pt = ffi.new('POINT')
            if user32.GetCursorPos(pt) == 0 then return end
            local hmon = user32.MonitorFromPoint(pt[0], MONITOR_DEFAULTTONEAREST)
            if hmon == nil then return end
            local mi = ffi.new('MONITORINFO')
            mi.cbSize = ffi.sizeof(mi)
            if user32.GetMonitorInfoA(hmon, mi) == 0 then return end
            local left = tonumber(mi.rcMonitor.left)
            local top = tonumber(mi.rcMonitor.top)
            local x = left + 80
            local y = top + 80
            mp.set_property_native('window-x', x)
            mp.set_property_native('window-y', y)
            mp.msg.info(string.format('startscreen: moved window to monitor at %d,%d', left, top))
        end
        pcall(detect_and_move)
        mp.add_hook('on_before_start_file', 10, function() pcall(detect_and_move) end)
    else
        msg.warn('startscreen: ffi unavailable; cannot detect cursor monitor')
    end
end

-- Expose a simple script-message for manual repositioning
mp.register_script_message('startscreen-detect', function() mp.commandv('script-message', 'startscreen-detect') end)
