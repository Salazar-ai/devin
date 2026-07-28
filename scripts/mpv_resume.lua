-- mpv_resume.lua -- OSD timestamp readout + per-file resume positions.
--
--   t          show "position / duration (percent)" on the OSD
--   on quit    store the last known playback position in ~/.mpv_resume.json
--   on load    seek to the stored position for that file, if any
--
-- Tested against the mpv v0.41 scripting API.

local mp = require "mp"
local msg = require "mp.msg"
local utils = require "mp.utils"

local STATE_FILE = mp.command_native({"expand-path", "~/.mpv_resume.json"})
local MIN_POSITION = 10 -- don't store/resume positions below this (seconds)
local END_MARGIN = 10 -- positions this close to the end count as "finished"
local OSD_DURATION = 3

local current_key = nil
local last_pos = nil
local last_duration = nil

local function format_time(seconds)
    local sign = seconds < 0 and "-" or ""
    seconds = math.floor(math.abs(seconds))
    return string.format("%s%02d:%02d:%02d", sign, math.floor(seconds / 3600),
                         math.floor(seconds / 60) % 60, seconds % 60)
end

-- Absolute path for local files, the URL itself for anything streamed.
local function position_key()
    local path = mp.get_property("path")
    if not path or path == "" then
        return nil
    end
    if path:find("://") then
        return path
    end
    return utils.join_path(utils.getcwd() or "", path)
end

local function read_state()
    local file = io.open(STATE_FILE, "r")
    if not file then
        return {}
    end
    local body = file:read("*a")
    file:close()
    local state = utils.parse_json(body or "")
    if type(state) ~= "table" then
        msg.warn("ignoring malformed state file " .. STATE_FILE)
        return {}
    end
    return state
end

local function write_state(state)
    local body = utils.format_json(state)
    if not body then
        msg.error("could not serialize playback positions")
        return
    end
    local file, err = io.open(STATE_FILE, "w")
    if not file then
        msg.error("could not write " .. STATE_FILE .. ": " .. tostring(err))
        return
    end
    file:write(body)
    file:close()
end

local function finished(position, duration)
    return duration ~= nil and position > duration - END_MARGIN
end

local function show_timestamp()
    local position = mp.get_property_osd("time-pos", "--:--:--")
    local duration = mp.get_property_osd("duration", "--:--:--")
    local percent = mp.get_property_number("percent-pos")
    local text = position .. " / " .. duration
    if percent then
        text = string.format("%s (%d%%)", text, percent)
    end
    mp.osd_message(text, OSD_DURATION)
end

local function resume()
    current_key = position_key()
    last_pos = nil
    last_duration = mp.get_property_number("duration")
    if not current_key then
        return
    end
    local position = read_state()[current_key]
    if type(position) ~= "number" or position < MIN_POSITION or
        finished(position, last_duration) then
        return
    end
    mp.commandv("seek", position, "absolute", "exact")
    mp.osd_message("Resumed from " .. format_time(position), OSD_DURATION)
    msg.info("resumed " .. current_key .. " at " .. format_time(position))
end

local function save_position()
    if not current_key or not last_pos then
        return
    end
    local state = read_state()
    if last_pos < MIN_POSITION or finished(last_pos, last_duration) then
        if state[current_key] == nil then
            current_key, last_pos = nil, nil
            return
        end
        state[current_key] = nil -- watched to the end: forget it
    else
        state[current_key] = last_pos
    end
    write_state(state)
    current_key, last_pos = nil, nil
end

mp.add_key_binding("t", "show-timestamp", show_timestamp)

-- Both properties are unset again by the time "end-file" / "shutdown" run, so
-- the last seen values are what save_position() gets to work with.
mp.observe_property("time-pos", "number", function(_, value)
    if value then
        last_pos = value
    end
end)

mp.observe_property("duration", "number", function(_, value)
    if value then
        last_duration = value
    end
end)

mp.register_event("file-loaded", resume)
-- "end-file" covers switching files inside a playlist.
mp.register_event("end-file", save_position)
mp.register_event("shutdown", save_position)
