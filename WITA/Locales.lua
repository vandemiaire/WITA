-- ============================================================================
-- Locales.lua : les traductions de l'interface
-- Chargé en premier (voir WITA.toc), car tous les autres fichiers utilisent
-- ns.L dès leur chargement.
--
-- Utilisation dans les autres fichiers :
--   local L = ns.L
--   header:SetText(L["General"])   -- affiche "Général" sur un client français
-- ============================================================================

-- Voir Core.lua pour l'explication de "..." et de "ns".
local _, ns = ...

-- Traductions de l'interface. Les clés sont les textes anglais : une
-- traduction manquante s'affiche donc en anglais au lieu de provoquer une
-- erreur. Pour ajouter une langue, ajouter un bloc "if locale == ...".
--
-- Comment ça marche : setmetatable attache à la table une "métatable", qui
-- modifie son comportement. Normalement, lire une clé absente d'une table
-- renvoie nil. Avec __index, Lua appelle à la place notre fonction, qui
-- renvoie simplement la clé elle-même. Ainsi :
--   L["Guild"] renvoie "Guilde" si la traduction a été définie plus bas,
--   et "Guild" sinon.
-- (Le "_" est le paramètre "table", qu'on n'utilise pas.)
local L = setmetatable({}, { __index = function(_, key) return key end })
ns.L = L  -- rangé dans ns pour être accessible aux autres fichiers

-- GetLocale() est fourni par WoW : "frFR", "enUS", "deDE", "esES"...
local locale = GetLocale()

-- Sur un client français, on remplit la table. Sur tout autre client, elle
-- reste vide et chaque texte s'affiche en anglais (grâce à __index).
if locale == "frFR" then
    -- Config.lua
    L["Replaces chat acronyms with their full meaning."] = "Remplace les acronymes du chat par leur signification."
    L["General"] = "Général"
    L["Enable WITA"] = "Activer WITA"
    L["Turns acronym replacement on or off."] = "Active ou désactive le remplacement des acronymes."
    L["Color added text"] = "Colorer le texte ajouté"
    L["Shows the added part (translation or acronym) in a different color."] = "Affiche la partie ajoutée (traduction ou acronyme) dans une autre couleur."
    L["Translated text color"] = "Couleur du texte traduit"
    L["Use short texts"] = "Utiliser les textes abrégés"
    L["Uses a shorter meaning when one exists (e.g. WTS: \"Sell\" instead of \"Want to sell\")."] = "Utilise une signification plus courte quand elle existe (ex. WTS : « Vend » au lieu de « Cherche à vendre »)."
    L["Click to choose the color of translations."] = "Cliquer pour choisir la couleur des traductions."
    L["Translation display:"] = "Affichage des traductions :"
    L["Meaning language"] = "Langue des significations"
    L["Automatic (client language)"] = "Automatique (langue du client)"
    L["Processed channels"] = "Canaux traités"
    L["Test"] = "Tester"
    L["Unable to add the configuration page to the AddOns menu."] = "Impossible d'ajouter la page de configuration au menu AddOns."
    L["Settings are in Options > AddOns > WITA."] = "Les réglages sont dans Options > AddOns > WITA."

    -- Core.lua (modes d'affichage)
    L["Acronym + (translation)"] = "Acronyme + (traduction)"
    L["Acronym + [translation]"] = "Acronyme + [traduction]"
    L["Acronym + « translation »"] = "Acronyme + « traduction »"
    L["Translation + (acronym)"] ="Traduction + (acronyme)"
    L["Translation only (colored)"] = "Traduction seule (colorée)"
    L["Translation only (uncolored)"] = "Traduction seule (non colorée)"

    -- ChatFilter.lua (groupes de canaux)
    L["Channels"] = "Canaux"
    L["General, Trade, Looking for Group, custom channels, communities"] = "Général, Commerce, Recherche de groupe, canaux personnalisés, communautés"
    L["Say / Yell"] = "Dire / Crier"
    L["Say, Yell, Emotes"] = "Dire, Crier, Emotes"
    L["Guild"] = "Guilde"
    L["All guild messages (including guild master) and Officer"] = "Tous les messages de guilde (y compris le maître de guilde) et Officiers"
    L["Whisper"] = "Chuchoter"
    L["Received and sent whispers, including Battle.net"] = "Chuchotements reçus et envoyés, y compris Battle.net"
    L["Party and raid"] = "Groupe et raid"
    L["Party, raid, raid warnings, instance, battleground, including leaders"] = "Groupe, raid, avertissements de raid, instance, champ de bataille, y compris les chefs"
    L["Unable to register the chat filter (API not found)."] = "Impossible d'enregistrer le filtre de chat (API introuvable)."

    -- Commands.lua
    L["Addon enabled"] = "Addon activé"
    L["Addon disabled"] = "Addon désactivé"
    L["Usage: /wita (settings) | /wita on | /wita off"] = "Usage : /wita (configuration) | /wita on | /wita off"
end
