local ADDON_NAME, ns = ...

-- Exposé globalement pour le débogage (/dump WITA.db)
_G.WITA = ns

ns.DEFAULTS = {
    enabled  = true,
    mode     = "replace",   -- voir ns.DISPLAY_MODES
    lang     = "auto",      -- "auto" (selon le client), "fr" ou "en"
    color    = true,        -- colorer le texte remplacé
    colorHex = "ffc0c0c0",  -- couleur AARRGGBB (gris clair)
    channels = {            -- groupes de canaux de chat traités (voir ChatFilter.lua)
        channel = true,     -- Canaux (Général, Commerce, canaux perso...)
        say     = true,     -- Dire / Crier
        guild   = true,     -- Guilde / Officiers
        whisper = true,     -- Chuchoter
        group   = true,     -- Groupe, raid, instance
    },
}

-- Modes d'affichage, dans l'ordre de la liste déroulante de la configuration.
ns.DISPLAY_MODES = {
    { value = "append",   label = ns.L["Acronym + (translation)"], example = "LFM (Looking For More)" },
    { value = "brackets", label = ns.L["Acronym + [translation]"], example = "LFM [Looking For More]" },
    { value = "replace",  label = ns.L["Translation only"],        example = "Looking For More" },
}

function ns:GetDisplayMode(value)
    for _, mode in ipairs(self.DISPLAY_MODES) do
        if mode.value == value then return mode end
    end
end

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

-- Complète "target" avec les valeurs par défaut manquantes, y compris dans
-- les sous-tables (ex. une nouvelle clé dans "channels" après une mise à jour).
local function MergeDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if target[key] == nil then
            target[key] = type(value) == "table" and CopyTable(value) or value
        elseif type(value) == "table" and type(target[key]) == "table" then
            MergeDefaults(target[key], value)
        end
    end
end

-- Clés d'anciennes versions, supprimées de la sauvegarde.
local OBSOLETE_KEYS = { "custom", "disabled" }

function ns:InitDB()
    WITA_DB = WITA_DB or {}
    for _, key in ipairs(OBSOLETE_KEYS) do
        WITA_DB[key] = nil
    end
    MergeDefaults(WITA_DB, self.DEFAULTS)
    self.db = WITA_DB
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
    if name ~= ADDON_NAME then return end
    self:UnregisterEvent("ADDON_LOADED")

    ns:InitDB()
    ns:RebuildLookup()
    ns:RegisterChatFilters()
    ns:CreateConfigPanel()
end)
