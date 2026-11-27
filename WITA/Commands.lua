local _, ns = ...

local function FindDefault(acr)
    local lw = acr:lower()
    for _, entry in ipairs(ns.Acronyms) do
        if entry[1]:lower() == lw then return entry end
    end
end

local function FindCustomKey(acr)
    local lw = acr:lower()
    for key in pairs(ns.db.custom) do
        if key:lower() == lw then return key end
    end
end

local function OnOff(value)
    return value and "|cff44ff44activé|r" or "|cffff4444désactivé|r"
end

local function PrintHelp()
    ns:Print("Commandes :")
    print("  /wita on | off — active/désactive l'addon")
    print("  /wita mode replace | append — remplacer ou ajouter entre parenthèses")
    print("  /wita lang auto | fr | en — langue des significations")
    print("  /wita color on | off — colorer le texte remplacé")
    print("  /wita add <acronyme> <signification> — ajouter/modifier")
    print("  /wita remove <acronyme> — supprimer/désactiver")
    print("  /wita restore <acronyme> — réactiver un acronyme par défaut")
    print("  /wita list [texte] — chercher dans le dictionnaire")
    print("  /wita test <message> — tester le remplacement")
    print("  /wita status — afficher la configuration")
    print("  /wita reset — tout réinitialiser")
end

local function PrintStatus()
    local db = ns.db
    local customCount, disabledCount = 0, 0
    for _ in pairs(db.custom) do customCount = customCount + 1 end
    for _ in pairs(db.disabled) do disabledCount = disabledCount + 1 end
    ns:Print(("Addon %s | mode : %s | langue : %s (%s) | couleur : %s"):format(
        OnOff(db.enabled), db.mode, db.lang, ns:GetLanguage(), OnOff(db.color)))
    print(("  %d acronymes par défaut, %d personnalisés, %d désactivés"):format(
        #ns.Acronyms, customCount, disabledCount))
end

local handlers = {}

handlers.on = function()
    ns.db.enabled = true
    ns:Print("Addon " .. OnOff(true))
end

handlers.off = function()
    ns.db.enabled = false
    ns:Print("Addon " .. OnOff(false))
end

handlers.mode = function(arg)
    arg = arg:lower()
    if arg ~= "replace" and arg ~= "append" then
        return ns:Print("Usage : /wita mode replace | append")
    end
    ns.db.mode = arg
    ns:InvalidateCache()
    ns:Print("Mode : " .. arg)
end

handlers.lang = function(arg)
    arg = arg:lower()
    if arg ~= "auto" and arg ~= "fr" and arg ~= "en" then
        return ns:Print("Usage : /wita lang auto | fr | en")
    end
    ns.db.lang = arg
    ns:RebuildLookup()
    ns:Print("Langue : " .. arg .. " (" .. ns:GetLanguage() .. ")")
end

handlers.color = function(arg)
    arg = arg:lower()
    if arg ~= "on" and arg ~= "off" then
        return ns:Print("Usage : /wita color on | off")
    end
    ns.db.color = (arg == "on")
    ns:InvalidateCache()
    ns:Print("Couleur " .. OnOff(ns.db.color))
end

handlers.add = function(arg)
    local acr, expansion = arg:match("^(%S+)%s+(.+)$")
    if not acr then
        return ns:Print("Usage : /wita add <acronyme> <signification>")
    end
    local existing = FindCustomKey(acr)
    if existing then ns.db.custom[existing] = nil end
    ns.db.custom[acr] = expansion
    ns.db.disabled[acr:lower()] = nil
    ns:RebuildLookup()
    ns:Print(("Ajouté : %s → %s"):format(acr, expansion))
end

handlers.remove = function(arg)
    if arg == "" then return ns:Print("Usage : /wita remove <acronyme>") end
    local key = FindCustomKey(arg)
    if key then
        ns.db.custom[key] = nil
        ns:Print("Acronyme personnalisé supprimé : " .. key)
    end
    local default = FindDefault(arg)
    if default then
        ns.db.disabled[arg:lower()] = true
        ns:Print("Acronyme par défaut désactivé : " .. default[1] .. " (/wita restore pour le réactiver)")
    end
    if not key and not default then
        return ns:Print("Acronyme inconnu : " .. arg)
    end
    ns:RebuildLookup()
end

handlers.restore = function(arg)
    if arg == "" then return ns:Print("Usage : /wita restore <acronyme>") end
    if not ns.db.disabled[arg:lower()] then
        return ns:Print(arg .. " n'est pas désactivé.")
    end
    ns.db.disabled[arg:lower()] = nil
    ns:RebuildLookup()
    ns:Print("Acronyme réactivé : " .. arg)
end

handlers.list = function(arg)
    local filter = arg:lower()
    local column = (ns:GetLanguage() == "fr") and 2 or 3
    local results = {}

    for acr, expansion in pairs(ns.db.custom) do
        results[#results + 1] = { acr, expansion, "|cffffd100(perso)|r" }
    end
    for _, entry in ipairs(ns.Acronyms) do
        if not FindCustomKey(entry[1]) then
            local tag = ns.db.disabled[entry[1]:lower()] and "|cff888888(désactivé)|r" or ""
            results[#results + 1] = { entry[1], entry[column], tag }
        end
    end

    table.sort(results, function(a, b) return a[1]:lower() < b[1]:lower() end)

    local shown = 0
    for _, r in ipairs(results) do
        if filter == "" or r[1]:lower():find(filter, 1, true) or r[2]:lower():find(filter, 1, true) then
            print(("  |cff66ccff%s|r → %s %s"):format(r[1], r[2], r[3]))
            shown = shown + 1
        end
    end
    ns:Print(("%d résultat(s)."):format(shown))
end

handlers.test = function(arg)
    if arg == "" then return ns:Print("Usage : /wita test <message>") end
    ns:Print(ns:Expand(arg))
end

handlers.status = PrintStatus

handlers.reset = function()
    WITA_DB = {}
    for key, value in pairs(ns.DEFAULTS) do
        WITA_DB[key] = type(value) == "table" and CopyTable(value) or value
    end
    ns.db = WITA_DB
    ns:RebuildLookup()
    ns:Print("Configuration réinitialisée.")
end

handlers.help = PrintHelp

SLASH_WITA1 = "/wita"
SlashCmdList.WITA = function(input)
    local cmd, arg = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    local handler = handlers[cmd]
    if handler then
        handler(arg)
    elseif cmd == "" then
        PrintStatus()
        PrintHelp()
    else
        ns:Print("Commande inconnue : " .. cmd)
        PrintHelp()
    end
end
