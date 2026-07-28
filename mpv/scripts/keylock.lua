-- keylock.lua
local active = false
local key_binds = {}

-- A list of every single normal key to block
local keys_to_block = {
    "a","b","c","d","e","f","g","h","i","j","l","m","n","o","p","q","r","s","t","u","v","w","x","y","z",
    "SPACE","ENTER","ESC","BS","UP","DOWN","LEFT","RIGHT"
}

function toggle_lock()
    active = not active
    if active then
        mp.osd_message("Keyboard Locked")
        -- Bind all keyboard keys to a dummy empty function
        for _, key in ipairs(keys_to_block) do
            mp.add_forced_key_binding(key, "blocked_"..key, function() end)
        end
    else
        mp.osd_message("Keyboard Unlocked")
        -- Remove the forced blocks
        for _, key in ipairs(keys_to_block) do
            mp.remove_key_binding("blocked_"..key)
        end
    end
end

-- This exposes a command your input.conf can talk to
mp.register_script_message("toggle-keyboard-lock", toggle_lock)