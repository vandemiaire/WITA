local _, ns = ...

local CHAT_EVENTS = {
    "CHAT_MSG_SAY",
    "CHAT_MSG_YELL",
    "CHAT_MSG_EMOTE",
    "CHAT_MSG_WHISPER",
    "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_BN_WHISPER_INFORM",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER",
    "CHAT_MSG_CHANNEL",
    "CHAT_MSG_COMMUNITIES_CHANNEL",
}

-- Le filtre est appelé une fois par fenêtre de chat affichant le message :
-- on garde le dernier résultat en cache pour ne pas recalculer.
local lastIn, lastOut

function ns:InvalidateCache()
    lastIn, lastOut = nil, nil
end

local function Filter(self, event, msg, ...)
    if not ns.db or not ns.db.enabled then return false end
    -- Midnight : certains messages (en instance/combat) sont des "secret values"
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
    for _, event in ipairs(CHAT_EVENTS) do
        addFilter(event, Filter)
    end
end
