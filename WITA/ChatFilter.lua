-- ============================================================================
-- ChatFilter.lua : l'interception du chat
-- WoW permet aux addons d'enregistrer des "filtres" : des fonctions appelées
-- juste avant qu'un message s'affiche, qui peuvent le masquer ou le modifier.
-- C'est par là que WITA remplace les acronymes.
-- ============================================================================

-- Voir Core.lua pour "...", et Locales.lua pour ns.L.
local _, ns = ...
local L = ns.L

-- Groupes de canaux affichés dans la configuration, dans l'ordre d'affichage.
--   key   : nom du réglage dans ns.db.channels (voir ns.DEFAULTS, Core.lua)
--   label : nom de la case à cocher
--   desc  : infobulle de la case à cocher
ns.CHANNEL_GROUPS = {
    { key = "channel", label = L["Channels"],       desc = L["General, Trade, Looking for Group, custom channels, communities"] },
    { key = "say",     label = L["Say / Yell"],     desc = L["Say, Yell, Emotes"] },
    { key = "guild",   label = L["Guild"],          desc = L["All guild messages (including guild master) and Officer"] },
    { key = "whisper", label = L["Whisper"],        desc = L["Received and sent whispers, including Battle.net"] },
    { key = "group",   label = L["Party and raid"], desc = L["Party, raid, raid warnings, instance, battleground, including leaders"] },
}

-- Événement de chat -> groupe. Les événements absents du client sont sans effet.
-- Chaque type de message a son propre événement WoW (CHAT_MSG_...). Cette
-- table sert à deux choses : savoir quels événements filtrer, et retrouver
-- de quel groupe dépend un message pour vérifier s'il est activé.
local EVENT_GROUP = {
    CHAT_MSG_CHANNEL                = "channel",
    CHAT_MSG_COMMUNITIES_CHANNEL    = "channel",

    CHAT_MSG_SAY                    = "say",
    CHAT_MSG_YELL                   = "say",
    CHAT_MSG_EMOTE                  = "say",

    CHAT_MSG_GUILD                  = "guild",
    CHAT_MSG_OFFICER                = "guild",

    CHAT_MSG_WHISPER                = "whisper",   -- reçu
    CHAT_MSG_WHISPER_INFORM         = "whisper",   -- envoyé
    CHAT_MSG_BN_WHISPER             = "whisper",   -- Battle.net, reçu
    CHAT_MSG_BN_WHISPER_INFORM      = "whisper",   -- Battle.net, envoyé

    CHAT_MSG_PARTY                  = "group",
    CHAT_MSG_PARTY_LEADER           = "group",
    CHAT_MSG_RAID                   = "group",
    CHAT_MSG_RAID_LEADER            = "group",
    CHAT_MSG_RAID_WARNING           = "group",
    CHAT_MSG_INSTANCE_CHAT          = "group",
    CHAT_MSG_INSTANCE_CHAT_LEADER   = "group",
    CHAT_MSG_BATTLEGROUND           = "group",
    CHAT_MSG_BATTLEGROUND_LEADER    = "group",
}

-- Le filtre est appelé une fois par fenêtre de chat affichant le message :
-- on garde le dernier résultat en cache pour ne pas recalculer.
-- lastIn = dernier message reçu, lastOut = son résultat après remplacement.
local lastIn, lastOut

-- Vide le cache. À appeler dès qu'un réglage change le résultat (mode,
-- couleur, langue...), sinon le prochain message identique réutiliserait
-- l'ancien résultat.
function ns:InvalidateCache()
    lastIn, lastOut = nil, nil
end

-- La fonction de filtre, appelée par WoW pour chaque message.
-- Elle reçoit : la fenêtre de chat (self), le nom de l'événement, le texte
-- du message, puis d'autres informations (auteur, langue, canal...), que l'on
-- récupère toutes d'un coup dans "...".
-- Ce qu'elle renvoie :
--   false                   -> afficher le message tel quel
--   true                    -> masquer le message (WITA ne le fait jamais)
--   false, nouveauTexte, ... -> afficher le message avec le nouveau texte ;
--                              il faut renvoyer aussi tous les autres
--                              arguments, d'où le "..." à la fin.
local function Filter(self, event, msg, ...)
    local db = ns.db
    if not db or not db.enabled then return false end
    -- Groupe de ce canal désactivé dans les réglages ?
    if not db.channels[EVENT_GROUP[event]] then return false end
    -- Certains messages (en instance/combat) peuvent être des "secret values"
    -- illisibles par les addons. On les laisse passer tels quels.
    -- (issecretvalue n'existe que sur les clients récents : on vérifie
    -- d'abord qu'elle existe avant de l'appeler.)
    if issecretvalue and issecretvalue(msg) then return false end
    if type(msg) ~= "string" or msg == "" then return false end

    -- Nouveau message : on calcule le remplacement (Expander.lua).
    -- Même message que la fois précédente : on réutilise le résultat.
    if msg ~= lastIn then
        lastIn = msg
        lastOut = ns:Expand(msg)
    end

    -- On ne renvoie un nouveau texte que s'il y a eu un changement.
    if lastOut ~= msg then
        return false, lastOut, ...
    end
    return false
end

-- Enregistre le filtre pour chaque événement de chat de la liste.
-- Selon la version du client, la fonction d'enregistrement n'a pas le même
-- nom : on prend celle qui existe ("a or b" donne a s'il existe, sinon b).
function ns:RegisterChatFilters()
    local addFilter = ChatFrame_AddMessageEventFilter
        or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
    if not addFilter then
        self:Print("|cffff4444" .. L["Unable to register the chat filter (API not found)."] .. "|r")
        return
    end
    -- pairs sur EVENT_GROUP : "event" reçoit chaque clé (CHAT_MSG_SAY...),
    -- la valeur (le groupe) n'est pas utile ici.
    for event in pairs(EVENT_GROUP) do
        addFilter(event, Filter)
    end
end
