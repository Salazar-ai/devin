local function safe(fn)
    return function(...)
        local ok, err = xpcall(fn, debug.traceback, ...)
        if not ok then mp.msg.error("ERR|" .. tostring(err)) end
    end
end

local THRESHOLD = 180 -- seconds

local function on_end_file(event)
    local duration = mp.get_property_number("duration")
    if duration and duration < THRESHOLD then
        mp.command("delete-watch-later-config")
    end
end

mp.register_event("end-file", safe(on_end_file))