-- ============================================================================
-- Core.lua : le cœur de l'addon
-- Réglages par défaut, chargement de la sauvegarde, et démarrage de l'addon
-- quand WoW a fini de le charger.
-- ============================================================================

-- Quand WoW charge un fichier de l'addon, il lui passe deux valeurs, que l'on
-- récupère avec "..." :
--   ADDON_NAME : le nom du dossier de l'addon ("WITA")
--   ns         : une table vide, LA MÊME pour tous les fichiers de l'addon.
-- "ns" (namespace, espace de noms) sert de boîte commune : ce qu'un fichier y
-- range, les fichiers chargés ensuite peuvent le lire. Ça évite de créer des
-- variables globales, visibles par tous les autres addons.
local ADDON_NAME, ns = ...

-- Exception volontaire : on rend "ns" accessible globalement sous le nom WITA,
-- pour pouvoir l'inspecter en jeu avec la commande /dump WITA.db
-- (_G est la table qui contient toutes les variables globales de Lua.)
_G.WITA = ns

-- Valeurs par défaut des réglages. Elles servent à la première installation,
-- et pour compléter la sauvegarde quand une nouvelle version ajoute un réglage
-- (voir MergeDefaults plus bas).
ns.DEFAULTS = {
    enabled  = true,
    mode     = "replace",   -- voir ns.DISPLAY_MODES
    lang     = "auto",      -- "auto" (selon le client), "fr" ou "en"
    short    = false,       -- utiliser les formes abrégées ("Vend" au lieu de "Cherche à vendre")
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
-- C'est une liste (table indexée 1, 2, 3...) de petites tables :
--   value   : ce qui est enregistré dans la sauvegarde
--   label   : le nom affiché, traduit via ns.L (voir Locales.lua)
--   example : une fonction qui construit l'aperçu affiché en gris à côté du
--             nom, à partir d'un acronyme et de sa signification (voir
--             ns:GetModeExample plus bas). C'est une fonction et non un texte
--             fixe pour que l'aperçu suive la langue des significations.
ns.DISPLAY_MODES = {
    { value = "append",   label = ns.L["Acronym + (translation)"], example = function(acr, text) return acr .. " (" .. text .. ")" end },
    { value = "brackets", label = ns.L["Acronym + [translation]"], example = function(acr, text) return acr .. " [" .. text .. "]" end },
    { value = "quotes",   label = ns.L["Acronym + « translation »"], example = function(acr, text) return acr .. " « " .. text .. " »" end },
    { value = "reverse", label = ns.L["Translation + (acronym)"], example = function(acr, text) return text .. " (" .. acr .. ")" end },
    -- Deux variantes de « Traduction seule » : la valeur "replace" (colorée)
    -- est gardée telle quelle pour que les réglages déjà enregistrés restent
    -- valables ; "replacePlain" n'applique jamais la couleur.
    { value = "replace",      label = ns.L["Translation only (colored)"],   example = function(acr, text) return text end },
    { value = "replacePlain", label = ns.L["Translation only (uncolored)"], example = function(acr, text) return text end },
}

-- Renvoie la description d'un mode à partir de sa valeur ("append"...).
-- "function ns:Nom()" avec deux-points est un raccourci Lua : la fonction
-- reçoit automatiquement un paramètre caché "self", qui vaut ici "ns".
-- ipairs parcourt une liste dans l'ordre : "_" reçoit la position (ignorée),
-- "mode" reçoit l'élément.
function ns:GetDisplayMode(value)
    for _, mode in ipairs(self.DISPLAY_MODES) do
        if mode.value == value then return mode end
    end
    -- Pas trouvé : la fonction se termine sans "return", elle renvoie donc nil.
end

-- Acronyme utilisé pour les aperçus des modes d'affichage : court, pour que
-- la liste déroulante reste lisible ("GG (Bien joué)").
local EXAMPLE_ACRONYM = "GG"

-- Aperçu d'un mode, dans la langue des significations choisie :
-- "GG (Bien joué)" en français, "GG (Good game)" en anglais.
-- La signification est lue dans le dictionnaire (ns:GetMeaning, Expander.lua),
-- qui est déjà reconstruit dans la bonne langue. Le "or" sert de secours si
-- le dictionnaire n'est pas encore prêt.
function ns:GetModeExample(mode)
    local meaning = self:GetMeaning(EXAMPLE_ACRONYM) or "Good game"
    return mode.example(EXAMPLE_ACRONYM, meaning)
end

-- Affiche un message dans le chat, précédé de "WITA:" en bleu.
-- "|cffRRGGBB ... |r" est le codage couleur de WoW : |c commence une couleur
-- (ff = opacité, puis rouge, vert, bleu en hexadécimal), |r revient à la
-- couleur normale. Les "..." transmettent tous les arguments reçus à print.
function ns:Print(...)
    print("|cff66ccffWITA|r:", ...)
end

-- Langue des significations : "fr" ou "en".
-- "a and b or c" est l'équivalent Lua de "si a alors b sinon c".
-- "self.db and self.db.lang" évite une erreur si la sauvegarde n'est pas
-- encore chargée (self.db vaut alors nil).
function ns:GetLanguage()
    local lang = self.db and self.db.lang or "auto"
    if lang == "auto" then
        -- GetLocale() est fourni par WoW : "frFR", "enUS", "deDE"...
        return GetLocale() == "frFR" and "fr" or "en"
    end
    return lang
end

-- Complète "target" avec les valeurs par défaut manquantes, y compris dans
-- les sous-tables (ex. une nouvelle clé dans "channels" après une mise à jour).
-- Les réglages déjà présents ne sont jamais écrasés.
-- "local function" : la fonction n'est visible que dans ce fichier.
local function MergeDefaults(target, defaults)
    -- pairs parcourt toutes les paires clé/valeur d'une table (sans ordre).
    for key, value in pairs(defaults) do
        if target[key] == nil then
            -- Réglage absent : on prend la valeur par défaut. Pour une table,
            -- on en fait une copie (CopyTable est fourni par WoW), sinon la
            -- sauvegarde et ns.DEFAULTS partageraient la même table et
            -- modifier l'une modifierait l'autre.
            target[key] = type(value) == "table" and CopyTable(value) or value
        elseif type(value) == "table" and type(target[key]) == "table" then
            -- Sous-table déjà présente : on la complète à son tour
            -- (la fonction s'appelle elle-même, c'est de la récursivité).
            MergeDefaults(target[key], value)
        end
    end
end

-- Charge les réglages enregistrés.
-- WITA_DB est déclarée dans WITA.toc (## SavedVariables: WITA_DB) : WoW
-- l'enregistre sur le disque à la déconnexion et la recharge à la connexion.
-- À la toute première utilisation, elle n'existe pas encore (nil).
function ns:InitDB()
    WITA_DB = WITA_DB or {}            -- crée une table vide si besoin
    MergeDefaults(WITA_DB, self.DEFAULTS)
    self.db = WITA_DB                  -- raccourci utilisé partout : ns.db
end

-- Démarrage de l'addon.
-- Dans WoW, on réagit aux "événements" du jeu à l'aide d'un cadre (Frame),
-- même invisible. ADDON_LOADED est déclenché chaque fois qu'un addon a fini
-- de charger ses fichiers ET sa sauvegarde. Avant cet événement, WITA_DB
-- n'est pas encore disponible : c'est pour ça qu'on attend.
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
    -- L'événement arrive pour TOUS les addons : on ignore ceux des autres.
    if name ~= ADDON_NAME then return end
    -- Plus besoin d'être prévenu ensuite.
    self:UnregisterEvent("ADDON_LOADED")

    ns:InitDB()               -- réglages (ci-dessus)
    ns:RebuildLookup()        -- dictionnaire d'acronymes (Expander.lua)
    ns:RegisterChatFilters()  -- interception du chat (ChatFilter.lua)
    ns:CreateConfigPanel()    -- page de configuration (Config.lua)
end)
