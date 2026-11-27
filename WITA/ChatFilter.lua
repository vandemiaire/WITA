local _, ns = ...

-- Groupes de canaux affichés dans la configuration, dans l'ordre d'affichage.
ns.CHANNEL_GROUPS = {
    { key = "channel", label = "Canaux",           desc = "Général, Commerce, Recherche de groupe, canaux personnalisés, communautés" },
    { key = "say",     label = "Dire / Crier",     desc = "Dire, Crier, Emotes" },
    { key = "guild",   label = "Guilde",           desc = "Tous les messages de guilde (y compris le maître de guilde) et Officiers" },
    { key = "whisper", label = "Chuchoter",        desc = "Chuchotements reçus et envoyés, y compris Battle.net" },
    { key = "group",   label = "Groupe et raid",   desc = "Groupe, raid, avertissements de raid, instance, champ de bataille, y compris les chefs" },
}

-- Événement de chat -> groupe. Les événements absents du client sont sans effet.
local EVENT_GROUP = {
    CHAT_MSG_CHANNEL                = "channel",
    CHAT_MSG_COMMUNITIES_CHANNEL    = "channel",

    CHAT_MSG_SAY                    = "say",
    CHAT_MSG_YELL                   = "say",
    CHAT_MSG_EMOTE                  = "say",

    CHAT_MSG_GUILD                  = "guild",
    CHAT_MSG_OFFICER                = "guild",

    CHAT_MSG_WHISPER                = "whisper",
    CHAT_MSG_WHISPER_INFORM         = "whisper",
    CHAT_MSG_BN_WHISPER             = "whisper",
    CHAT_MSG_BN_WHISPER_INFORM      = "whisper",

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
local lastIn, lastOut

function ns:InvalidateCache()
    lastIn, lastOut = nil, nil
end

local function Filter(self, event, msg, ...)
    local db = ns.db
    if not db or not db.enabled then return false end
    if not db.channels[EVENT_GROUP[event]] then return false end
    -- Certains messages (en instance/combat) peuvent être des "secret values"
    -- illisibles par les addons. On les laisse passer tels quels.
    if issecretvalue and issecretvalue(msg) then return false end
    if type(msg) ~= "string" or msg == "" then return false end

    if msg ~= lastIn then
        lastIn = msg
        lastOut = ns:Expand(msg)
    end

    if lastOut ~= msg then
        return false, lastOut, ...
    end
    return false
end

function ns:RegisterChatFilters()
    local addFilter = ChatFrame_AddMessageEventFilter
        or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
    if not addFilter then
        self:Print("|cffff4444Impossible d'enregistrer le filtre de chat (API introuvable).|r")
        return
    end
    for event in pairs(EVENT_GROUP) do
        addFilter(event, Filter)
    end
end
