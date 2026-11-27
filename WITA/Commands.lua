-- ============================================================================
-- Commands.lua : la commande /wita
-- ============================================================================

-- Voir Core.lua pour "...", et Locales.lua pour ns.L.
local _, ns = ...
local L = ns.L

-- /wita       : ouvre la page de configuration (Options > AddOns > WITA)
-- /wita on    : active l'addon
-- /wita off   : désactive l'addon

-- Active ou désactive l'addon, puis l'annonce dans le chat (en vert ou en
-- rouge, voir le codage couleur dans ns:Print, Core.lua).
local function SetEnabled(value)
    ns.db.enabled = value
    ns:InvalidateCache()   -- le cache du filtre n'est plus valable
    ns:RefreshConfig()     -- met la case à cocher de la page à jour
    if value then
        ns:Print("|cff44ff44" .. L["Addon enabled"] .. "|r")
    else
        ns:Print("|cffff4444" .. L["Addon disabled"] .. "|r")
    end
end

-- Déclaration d'une commande de chat, à la manière de WoW :
--   SLASH_<NOM>1 = "/commande" : le texte à taper (SLASH_WITA2, 3... pour
--                                d'autres alias éventuels)
--   SlashCmdList.<NOM>          : la fonction appelée, qui reçoit le texte
--                                tapé après la commande
-- Ce sont deux variables globales (pas de "local") : c'est obligatoire,
-- WoW va les chercher là.
SLASH_WITA1 = "/wita"
SlashCmdList.WITA = function(input)
    -- On garde le premier mot, en minuscules : "/wita  ON" donne "on".
    -- "^%s*(%S*)" = espaces éventuels au début, puis un mot capturé.
    local cmd = (input or ""):match("^%s*(%S*)"):lower()
    if cmd == "on" then
        SetEnabled(true)
    elseif cmd == "off" then
        SetEnabled(false)
    elseif cmd == "" then
        ns:OpenConfig()   -- Config.lua
    else
        ns:Print(L["Usage: /wita (settings) | /wita on | /wita off"])
    end
end
