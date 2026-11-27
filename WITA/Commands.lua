local _, ns = ...

-- /wita       : ouvre la page de configuration (Options > AddOns > WITA)
-- /wita on    : active l'addon
-- /wita off   : désactive l'addon

local function SetEnabled(value)
    ns.db.enabled = value
    ns:InvalidateCache()
    ns:RefreshConfig()
    ns:Print("Addon " .. (value and "|cff44ff44activé|r" or "|cffff4444désactivé|r"))
end

SLASH_WITA1 = "/wita"
SlashCmdList.WITA = function(input)
    local cmd = (input or ""):match("^%s*(%S*)"):lower()
    if cmd == "on" then
        SetEnabled(true)
    elseif cmd == "off" then
        SetEnabled(false)
    elseif cmd == "" then
        ns:OpenConfig()
    else
        ns:Print("Usage : /wita (configuration) | /wita on | /wita off")
    end
end
