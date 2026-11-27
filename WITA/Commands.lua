local _, ns = ...
local L = ns.L

-- /wita       : ouvre la page de configuration (Options > AddOns > WITA)
-- /wita on    : active l'addon
-- /wita off   : désactive l'addon

local function SetEnabled(value)
    ns.db.enabled = value
    ns:InvalidateCache()
    ns:RefreshConfig()
    if value then
        ns:Print("|cff44ff44" .. L["Addon enabled"] .. "|r")
    else
        ns:Print("|cffff4444" .. L["Addon disabled"] .. "|r")
    end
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
        ns:Print(L["Usage: /wita (settings) | /wita on | /wita off"])
    end
end
