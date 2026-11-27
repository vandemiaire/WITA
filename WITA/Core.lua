local ADDON_NAME, ns = ...

-- Exposé globalement pour le débogage (/dump WITA.db)
_G.WITA = ns

ns.DEFAULTS = {
    enabled  = true,
    mode     = "replace",   -- "replace" : LFM -> Looking For More | "append" : LFM -> LFM (Looking For More)
    lang     = "auto",      -- "auto" (selon le client), "fr" ou "en"
    color    = true,        -- colorer le texte remplacé
    colorHex = "ff66ccff",  -- couleur AARRGGBB
    custom   = {},          -- [acronyme] = signification (ajouts de l'utilisateur, prioritaires)
    disabled = {},          -- [acronyme en minuscules] = true (acronymes par défaut désactivés)
}

function ns:Print(...)
    print("|cff66ccffWITA|r:", ...)
end

function ns:GetLanguage()
    local lang = self.db and self.db.lang or "auto"
    if lang == "auto" then
        return GetLocale() == "frFR" and "fr" or "en"
    end
    return lang
end

local function InitDB()
    WITA_DB = WITA_DB or {}
    for key, value in pairs(ns.DEFAULTS) do
        if WITA_DB[key] == nil then
            WITA_DB[key] = type(value) == "table" and CopyTable(value) or value
        end
    end
    ns.db = WITA_DB
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
    if name ~= ADDON_NAME then return end
    self:UnregisterEvent("ADDON_LOADED")

    InitDB()
    ns:RebuildLookup()
    ns:RegisterChatFilters()
end)
