local _, ns = ...

-- Un "mot" = suite de caractères alphanumériques ASCII ou d'octets UTF-8
-- (pour ne pas couper les mots accentués : "déjà" reste un seul mot).
local WORD_CHARS   = "%w\128-\255"
local WORD_PATTERN = "[" .. WORD_CHARS .. "]+"
local WORD_START   = "%f[" .. WORD_CHARS .. "]"
local WORD_END     = "%f[^" .. WORD_CHARS .. "]"

-- Séquences à ne jamais modifier (liens, couleurs, icônes, URLs...).
-- L'ordre compte : "||" (pipe échappé) doit passer en premier.
local PROTECT_PATTERNS = {
    "||",                       -- pipe littéral
    "|H.-|h.-|h",               -- liens (objets, sorts, joueurs...)
    "|T.-|t",                   -- textures
    "|A.-|a",                   -- atlas
    "|K.-|k",                   -- noms Battle.net protégés
    "|c%x%x%x%x%x%x%x%x",       -- début de couleur
    "|cn[^:]*:",                -- début de couleur nommée
    "|r",                       -- fin de couleur
    "|n",                       -- saut de ligne
    "{[^}]*}",                  -- marqueurs de raid {rt1}, {skull}...
    "%a[%w+.-]*://%S+",         -- URLs
    "www%.%S+",
}

-- Tables de recherche (reconstruites par RebuildLookup)
local exact   = {} -- casse exacte ou MAJUSCULES -> signification
local lower   = {} -- minuscules (hors ambigus) -> signification
local special = {} -- acronymes contenant de la ponctuation (M+, D/C, R.io...)

local function EscapeCaseInsensitive(acr)
    return (acr:gsub(".", function(c)
        if c:find("%a") then return "[" .. c:lower() .. c:upper() .. "]" end
        if c:find("%p") then return "%" .. c end
    end))
end

local function MakeSpecialPattern(acr)
    local pattern = EscapeCaseInsensitive(acr)
    if acr:sub(1, 1):find("%w") then pattern = WORD_START .. pattern end
    if acr:sub(-1):find("%w") then pattern = pattern .. WORD_END end
    return pattern
end

local function AddEntry(acr, expansion, isCustom)
    if acr:find("%p") then
        special[#special + 1] = { acr = acr, expansion = expansion, pattern = MakeSpecialPattern(acr) }
        return
    end
    exact[acr] = expansion
    exact[acr:upper()] = expansion
    local lw = acr:lower()
    if isCustom or not ns.Ambiguous[lw] then
        lower[lw] = expansion
    end
end

function ns:RebuildLookup()
    wipe(exact); wipe(lower); wipe(special)

    local column = (self:GetLanguage() == "fr") and 2 or 3
    for _, entry in ipairs(self.Acronyms) do
        if not self.db.disabled[entry[1]:lower()] then
            AddEntry(entry[1], entry[column], false)
        end
    end

    -- Les ajouts de l'utilisateur écrasent les valeurs par défaut
    for acr, expansion in pairs(self.db.custom) do
        AddEntry(acr, expansion, true)
    end

    -- Les plus longs d'abord ("MM+" avant "M+")
    table.sort(special, function(a, b) return #a.acr > #b.acr end)

    if self.InvalidateCache then self:InvalidateCache() end
end

local function Lookup(word)
    local expansion = exact[word]
    if expansion then return expansion end

    -- minuscules ("lfm") ou majuscule initiale en début de phrase ("Lfm")
    local lw = word:lower()
    if word == lw or word == (lw:gsub("^%a", string.upper)) then
        return lower[lw]
    end
end

local function Format(original, expansion)
    local db = ns.db
    local text = expansion
    if db.color then
        text = "|c" .. db.colorHex .. expansion .. "|r"
    end
    if db.mode == "append" then
        return original .. " (" .. text .. ")"
    end
    return text
end

--- Remplace les acronymes d'un message par leur signification.
function ns:Expand(msg)
    local stash = {}
    local function protect(s)
        stash[#stash + 1] = s
        return "\001" .. #stash .. "\002"
    end

    for _, pattern in ipairs(PROTECT_PATTERNS) do
        msg = msg:gsub(pattern, protect)
    end

    -- Le résultat est protégé pour ne pas être retraité par la passe suivante
    -- (ex. "Raider.IO" contient "IO").
    for _, sp in ipairs(special) do
        msg = msg:gsub(sp.pattern, function(match)
            return protect(Format(match, sp.expansion))
        end)
    end

    msg = msg:gsub(WORD_PATTERN, function(word)
        local expansion = Lookup(word)
        if expansion then
            return Format(word, expansion)
        end
    end)

    if #stash > 0 then
        msg = msg:gsub("\001(%d+)\002", function(i) return stash[tonumber(i)] end)
    end
    return msg
end
