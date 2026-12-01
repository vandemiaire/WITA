-- ============================================================================
-- Expander.lua : le moteur de remplacement
-- Reçoit un message de chat, y repère les acronymes du dictionnaire et les
-- remplace (ou les complète) par leur signification.
--
-- Rappel sur les "patterns" Lua, utilisés partout dans ce fichier : c'est
-- une version simplifiée des expressions régulières.
--   %w  une lettre ou un chiffre        %a  une lettre
--   %p  un signe de ponctuation         %x  un chiffre hexadécimal (0-9, a-f)
--   %d  un chiffre                      %S  tout sauf un espace
--   [...]  un caractère parmi ceux listés ; [^...] un caractère hors liste
--   +  une fois ou plus                 -  zéro fois ou plus, le moins possible
--   %  devant un symbole : le symbole lui-même ("%." = un vrai point)
--   %f[...]  "frontière" : la position où l'on passe d'un caractère hors de
--            l'ensemble à un caractère dans l'ensemble (sans en consommer)
-- ============================================================================

local _, ns = ...

-- Un "mot" = suite de caractères alphanumériques ASCII ou d'octets UTF-8
-- (pour ne pas couper les mots accentués : "déjà" reste un seul mot).
-- En UTF-8, les lettres accentuées sont codées sur plusieurs octets, tous
-- compris entre 128 et 255 : d'où "\128-\255" dans l'ensemble.
local WORD_CHARS   = "%w\128-\255"
local WORD_PATTERN = "[" .. WORD_CHARS .. "]+"   -- un mot entier
local WORD_START   = "%f[" .. WORD_CHARS .. "]"  -- position de début de mot
local WORD_END     = "%f[^" .. WORD_CHARS .. "]" -- position de fin de mot
-- (".." est l'opérateur de concaténation de texte en Lua.)

-- Même chose que WORD_PATTERN, mais avec deux "captures" (les parenthèses) :
--   ()      capture la POSITION du mot dans le message (un nombre)
--   (...)   capture le mot lui-même
-- La position sert à savoir si le mot est en début de phrase.
local WORD_CAPTURE = "()(" .. WORD_PATTERN .. ")"

-- Séquences à ne jamais modifier (liens, couleurs, icônes, URLs...).
-- WoW insère dans les messages des codes commençant par "|" : sans cette
-- protection, on risquerait par exemple de remplacer un mot à l'intérieur
-- d'un lien d'objet et de le casser.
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
-- Ce sont des dictionnaires : exact["LFM"] = "Looking for more".
-- Chercher une clé dans une table est quasi instantané, bien plus rapide que
-- parcourir les ~200 acronymes pour chaque mot de chaque message.
local exact   = {} -- casse exacte ou MAJUSCULES -> signification
local lower   = {} -- minuscules (hors ambigus) -> signification
local special = {} -- acronymes contenant de la ponctuation (M+, D/C, R.io...)
-- Version "milieu de phrase" des significations, avec une minuscule au début :
-- decap["Dégâts par seconde"] = "dégâts par seconde".
-- Absente pour les noms propres ("Temple noir", "Dragonflight"...), qui
-- gardent toujours leur majuscule.
local decap   = {}

-- Transforme un acronyme en pattern insensible à la casse :
-- "M+" devient "[mM]%+". Chaque lettre devient "[minuscule MAJUSCULE]",
-- chaque ponctuation est précédée de "%" pour être prise littéralement
-- (sinon "+" ou "." auraient leur sens spécial de pattern).
-- gsub(".", fonction) appelle la fonction pour chaque caractère et le
-- remplace par ce qu'elle renvoie ; si elle ne renvoie rien (chiffres),
-- le caractère est gardé tel quel.
-- Les parenthèses autour de acr:gsub(...) ne gardent que le premier résultat
-- (gsub renvoie aussi le nombre de remplacements, inutile ici).
local function EscapeCaseInsensitive(acr)
    return (acr:gsub(".", function(c)
        if c:find("%a") then return "[" .. c:lower() .. c:upper() .. "]" end
        if c:find("%p") then return "%" .. c end
    end))
end

-- Pattern complet pour un acronyme avec ponctuation : on ajoute des
-- frontières de mot pour ne pas trouver "M+" au milieu de "MM+" ou "XM+".
-- acr:sub(1, 1) est le premier caractère, acr:sub(-1) le dernier.
-- Une frontière n'a de sens que si le bord de l'acronyme est une lettre ou
-- un chiffre (pas après le "+" final de "M+", par exemple).
local function MakeSpecialPattern(acr)
    local pattern = EscapeCaseInsensitive(acr)
    if acr:sub(1, 1):find("%w") then pattern = WORD_START .. pattern end
    if acr:sub(-1):find("%w") then pattern = pattern .. WORD_END end
    return pattern
end

-- Une entrée du dictionnaire est-elle un nom propre (extension, raid,
-- addon, spécialisation...) ? Il n'y a pas de colonne pour ça dans le
-- dictionnaire, on le devine avec deux indices :
--   1. même texte en français et en anglais ("Dragonflight", "BigWigs") ;
--   2. une majuscule ailleurs qu'en première lettre dans la signification
--      anglaise ("Black Temple", "Raider.IO"), car les noms communs anglais
--      du dictionnaire sont écrits en minuscules sauf la première lettre.
-- en:sub(2) est le texte sans sa première lettre ; %u = une majuscule.
local function IsProperNoun(entry)
    local fr, en = entry[2], entry[3]
    return fr == en or en:sub(2):find("%u") ~= nil
end

-- Met la première lettre en minuscule : "Dégâts par seconde" -> "dégâts...".
-- Renvoie nil quand il ne faut pas y toucher.
-- string.lower ne connaît que les lettres sans accent. Pour les lettres
-- accentuées (À, É, Ç...), codées en UTF-8 sur deux octets, on s'en occupe
-- à la main : le premier octet vaut 195, et pour les majuscules le second
-- est entre 128 et 158 (sauf 151, le signe ×). La minuscule correspondante
-- a le même premier octet et un second octet plus grand de 32
-- (À = 195,128 -> à = 195,160). text:byte(1, 2) renvoie les codes des deux
-- premiers octets ; string.char fait l'inverse.
local function LowerFirst(text)
    local b1, b2 = text:byte(1, 2)
    if b1 == 195 and b2 and b2 >= 128 and b2 <= 158 and b2 ~= 151 then
        return text:sub(1, 1) .. string.char(b2 + 32) .. text:sub(3)
    end
    -- Commence par un sigle en majuscules ("DPS de mêlée") : on n'y touche pas.
    if text:find("^%u%u") then return nil end
    -- "^%u" = une majuscule au tout début ; gsub la passe en minuscule.
    return (text:gsub("^%u", string.lower))
end

-- L'acronyme commence-t-il une phrase ? "src" est le message, "pos" la
-- position de l'acronyme. On regarde le dernier caractère (hors espaces)
-- qui le précède :
--   aucun          -> début du message, donc début de phrase
--   . ! ou ?       -> fin de la phrase précédente
--   autre chose    -> milieu de phrase
-- "(%S)%s*$" : un caractère non blanc capturé, suivi d'espaces éventuels
-- jusqu'à la fin ($) du texte.
local function IsSentenceStart(src, pos)
    local before = src:sub(1, pos - 1):match("(%S)%s*$")
    return before == nil or before:find("[%.!%?]") ~= nil
end

-- Range un acronyme dans la bonne table de recherche.
local function AddEntry(acr, expansion)
    if acr:find("%p") then
        -- Avec ponctuation : il ne sera pas trouvé par le découpage en mots,
        -- on le cherchera avec son propre pattern.
        -- special[#special + 1] ajoute à la fin de la liste (# = longueur).
        -- Le pattern est entouré de captures, comme WORD_CAPTURE : la
        -- position, puis l'acronyme trouvé.
        special[#special + 1] = { acr = acr, expansion = expansion, pattern = "()(" .. MakeSpecialPattern(acr) .. ")" }
        return
    end
    -- Casse du dictionnaire ("AoE") et tout en majuscules ("AOE").
    exact[acr] = expansion
    exact[acr:upper()] = expansion
    -- Tout en minuscules ("aoe"), sauf pour les acronymes qui sont aussi des
    -- mots courants ("de", "ah"...), listés dans Data/Ambiguous.lua.
    local lw = acr:lower()
    if not ns.Ambiguous[lw] then
        lower[lw] = expansion
    end
end

-- (Re)construit les tables de recherche à partir du dictionnaire
-- (Data/Acronyms.lua). Appelée au démarrage et quand on change de langue.
function ns:RebuildLookup()
    -- wipe (fourni par WoW) vide une table sans en créer une nouvelle.
    wipe(exact); wipe(lower); wipe(special); wipe(decap)

    -- Chaque entrée du dictionnaire est { acronyme, français, anglais }, plus
    -- parfois deux colonnes de formes abrégées { ..., français abrégé,
    -- anglais abrégé } : la colonne 2 (ou 4 en abrégé) pour le français,
    -- la 3 (ou 5) pour l'anglais.
    local isFrench = (self:GetLanguage() == "fr")
    local column = isFrench and 2 or 3
    local shortColumn = isFrench and 4 or 5
    local useShort = self.db and self.db.short
    for _, entry in ipairs(self.Acronyms) do
        -- "a and b or c" : la forme abrégée si l'option est cochée ET que
        -- l'entrée en a une, sinon la forme complète. La plupart des entrées
        -- n'ont pas de forme abrégée : entry[shortColumn] vaut alors nil.
        local expansion = useShort and entry[shortColumn] or entry[column]
        AddEntry(entry[1], expansion)
        if not IsProperNoun(entry) then
            decap[expansion] = LowerFirst(expansion)
        end
    end

    -- Les plus longs d'abord ("MM+" avant "M+")
    -- table.sort trie avec une fonction de comparaison : elle renvoie vrai
    -- si "a" doit passer avant "b". #a.acr est la longueur du texte.
    table.sort(special, function(a, b) return #a.acr > #b.acr end)

    -- Le cache du filtre de chat contient des résultats calculés avec
    -- l'ancien dictionnaire : on le vide. Le "if" vérifie que la fonction
    -- existe déjà (elle est définie dans ChatFilter.lua).
    if self.InvalidateCache then self:InvalidateCache() end
end

-- Cherche la signification d'un mot. Renvoie nil si ce n'est pas un acronyme.
local function Lookup(word)
    local expansion = exact[word]
    if expansion then return expansion end

    -- minuscules ("lfm") ou majuscule initiale en début de phrase ("Lfm")
    -- Les autres mélanges ("lFm") sont ignorés : probablement pas un acronyme.
    -- (lw:gsub("^%a", string.upper)) met en majuscule la première lettre ;
    -- "^" signifie "au début du texte".
    local lw = word:lower()
    if word == lw or word == (lw:gsub("^%a", string.upper)) then
        return lower[lw]
    end
end

-- Signification d'un acronyme écrit exactement comme dans le dictionnaire,
-- dans la langue choisie ("GG" -> "Bien joué"). Utilisé pour les aperçus
-- des modes d'affichage (Core.lua).
function ns:GetMeaning(acr)
    return exact[acr]
end

-- Construit le texte qui remplace un acronyme, selon le mode d'affichage
-- et la couleur choisis dans les réglages.
-- original  : l'acronyme tel qu'écrit dans le message ("lfm")
-- expansion : sa signification ("Looking for more")
-- atStart   : vrai si l'acronyme commence une phrase
local function Format(original, expansion, atStart)
    local db = ns.db

    -- Quand la traduction prend la place de l'acronyme dans la phrase
    -- (modes "reverse", "replace" et "replacePlain"), on enlève sa majuscule
    -- en milieu de phrase : "need dégâts par seconde" plutôt que "need Dégâts
    -- par seconde". Entre parenthèses, crochets ou guillemets (autres modes),
    -- elle est gardée. "decap[expansion] or expansion" : la version en
    -- minuscule si elle existe, sinon le texte d'origine (noms propres).
    if not atStart and (db.mode == "reverse" or db.mode == "replace" or db.mode == "replacePlain") then
        expansion = decap[expansion] or expansion
    end

    -- Applique la couleur choisie à un morceau de texte (si l'option est
    -- active). Les parenthèses / crochets font partie du texte coloré.
    local function Colorize(text)
        if db.color then
            return "|c" .. db.colorHex .. text .. "|r"   -- codage couleur WoW
        end
        return text
    end

    if db.mode == "append" then
        return original .. " " .. Colorize("(" .. expansion .. ")")   -- "lfm (Looking for more)"
    elseif db.mode == "brackets" then
        return original .. " " .. Colorize("[" .. expansion .. "]")   -- "lfm [Looking for more]"
    elseif db.mode == "quotes" then
        -- Guillemets français, avec une espace à l'intérieur comme le veut
        -- la typographie française. Ils sont colorés avec la traduction.
        return original .. " " .. Colorize("« " .. expansion .. " »")  -- "lfm « Looking for more »"
    elseif db.mode == "reverse" then
        -- Ici c'est l'inverse : la traduction reste en couleur normale, et
        -- c'est l'acronyme entre parenthèses qui est coloré.
        return expansion .. " " .. Colorize("(" .. original .. ")")   -- "Looking for more (lfm)"
    elseif db.mode == "replacePlain" then
        -- Traduction seule, jamais colorée, même si l'option couleur est active.
        return expansion                                               -- "Looking for more"
    end
    return Colorize(expansion) -- "replace" : traduction seule, colorée si l'option est active
end

--- Remplace les acronymes d'un message par leur signification.
-- Fonctionne en quatre étapes :
--   1. les séquences à protéger sont mises de côté et remplacées par des
--      marqueurs ;
--   2. les acronymes avec ponctuation sont remplacés ;
--   3. le message est découpé en mots, et chaque mot est cherché dans le
--      dictionnaire ;
--   4. les séquences mises de côté sont remises à leur place.
function ns:Expand(msg)
    -- "stash" garde les morceaux mis de côté. "protect" est une fonction
    -- définie DANS Expand : elle a accès à "stash" (on appelle ça une
    -- fermeture, ou closure).
    -- Elle remplace le morceau par un marqueur "\001" numéro "\002" : \001
    -- et \002 sont des caractères invisibles qui n'apparaissent jamais dans
    -- un vrai message, et qui ne sont pas des lettres, donc jamais pris pour
    -- un mot à l'étape 3.
    local stash = {}
    local function protect(s)
        stash[#stash + 1] = s
        return "\001" .. #stash .. "\002"
    end

    -- Étape 1. gsub(pattern, fonction) remplace chaque correspondance par ce
    -- que renvoie la fonction.
    for _, pattern in ipairs(PROTECT_PATTERNS) do
        msg = msg:gsub(pattern, protect)
    end

    -- Étape 2.
    -- Le résultat est protégé pour ne pas être retraité par la passe suivante
    -- (ex. "Raider.IO" contient "IO").
    -- Grâce aux captures du pattern, la fonction reçoit la position puis
    -- l'acronyme. La position se rapporte au message AVANT ce gsub : on le
    -- garde donc de côté dans "src" pour regarder ce qui précède.
    for _, sp in ipairs(special) do
        local src = msg
        msg = src:gsub(sp.pattern, function(pos, match)
            return protect(Format(match, sp.expansion, IsSentenceStart(src, pos)))
        end)
    end

    -- Étape 3. Si la fonction ne renvoie rien (nil), gsub garde le mot tel
    -- quel : seuls les acronymes connus sont remplacés.
    local src = msg
    msg = src:gsub(WORD_CAPTURE, function(pos, word)
        local expansion = Lookup(word)
        if expansion then
            return Format(word, expansion, IsSentenceStart(src, pos))
        end
    end)

    -- Étape 4. "(%d+)" capture le numéro du marqueur ; tonumber le convertit
    -- de texte en nombre pour retrouver le morceau dans stash.
    if #stash > 0 then
        msg = msg:gsub("\001(%d+)\002", function(i) return stash[tonumber(i)] end)
    end
    return msg
end
