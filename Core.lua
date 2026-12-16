local addonName, Bruh = ...

Bruh.chatTypes = {
    { "GUILD", "Guild" },
    { "OFFICER", "Officer" },
    { "PARTY", "Party" },
    { "RAID", "Raid" },
    { "INSTANCE_CHAT", "Instance / battleground" },
    { "SAY", "Say" },
    { "YELL", "Yell" },
    { "WHISPER", "Whispers" },
    { "BN_WHISPER", "Battle.net whispers" },
    { "CHANNEL", "Public / custom channels" },
}

local eventTypes = {
    CHAT_MSG_GUILD = "GUILD",
    CHAT_MSG_OFFICER = "OFFICER",
    CHAT_MSG_PARTY = "PARTY",
    CHAT_MSG_PARTY_LEADER = "PARTY",
    CHAT_MSG_RAID = "RAID",
    CHAT_MSG_RAID_LEADER = "RAID",
    CHAT_MSG_INSTANCE_CHAT = "INSTANCE_CHAT",
    CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_CHAT",
    CHAT_MSG_SAY = "SAY",
    CHAT_MSG_YELL = "YELL",
    CHAT_MSG_WHISPER = "WHISPER",
    CHAT_MSG_WHISPER_INFORM = "WHISPER",
    CHAT_MSG_BN_WHISPER = "BN_WHISPER",
    CHAT_MSG_BN_WHISPER_INFORM = "BN_WHISPER",
    CHAT_MSG_CHANNEL = "CHANNEL",
}

local cooldowns = {}
local chains = {}
local manualOnly = {}
local ready = false
local lastAttempt
local recentAttempt
local COOLDOWN = 3
local CHAIN_QUIET = 6
local GUILD_RETRY_DELAY = 7 * 24 * 60 * 60
local clientBuild = GetBuildInfo and select(2, GetBuildInfo())

local function newGuildPause()
    return { build = clientBuild, retryAt = GetServerTime() + GUILD_RETRY_DELAY }
end

local function guildRetryWait(pause)
    if not pause or pause.build ~= clientBuild then
        return 0
    end
    return math.max(0, pause.retryAt - GetServerTime())
end

local function battleNetSend()
    return C_BattleNet and C_BattleNet.SendWhisper or BNSendWhisper
end

local function isSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function channelKey(name)
    return name:lower()
end

local function chatLocked()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
        and C_ChatInfo.InChatMessagingLockdown()
end

local function fullName(name, realm)
    if not name or name == "" then
        return nil
    end
    if not name:find("-", 1, true) then
        realm = realm or (GetNormalizedRealmName and GetNormalizedRealmName())
            or GetRealmName()
        name = name .. "-" .. realm:gsub("%s+", "")
    end
    return name:lower()
end

local function isSelf(sender, guid)
    local playerGUID = UnitGUID("player")
    if guid and guid ~= "" and playerGUID then
        return guid == playerGUID
    end
    local name, realm
    if UnitFullName then
        name, realm = UnitFullName("player")
    else
        name, realm = UnitName("player")
    end
    return fullName(sender) == fullName(name, realm)
end

function Bruh:Print(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffc080ffFoxyy Bruh:|r " .. message)
    end
end

function Bruh:Debug(message)
    if self.debugEnabled then
        self:Print("Debug: " .. message)
    end
end

function Bruh:GetChannels()
    local result = {}
    if GetChannelList then
        local channels = { GetChannelList() }
        for i = 1, #channels, 3 do
            local id, name, disabled = channels[i], channels[i + 1], channels[i + 2]
            if type(id) == "number" and id > 0 and type(name) == "string" then
                result[#result + 1] = {
                    id = id,
                    name = name,
                    key = channelKey(name),
                    disabled = disabled,
                }
            end
        end
    end
    return result
end

function Bruh:GetWords()
    local words = {}
    for word in pairs(self.db.words) do
        words[#words + 1] = word
    end
    table.sort(words)
    return words
end

function Bruh:GetReply(word)
    return self.db.replies[word] or word
end

function Bruh:AddWord(value)
    local word, reply = self:NormalizeWord(value)
    if not word then
        return false, "Enter a word or phrase (up to 255 bytes), without line breaks or |."
    end
    if self.db.words[word] ~= nil then
        return false, "That trigger is already listed. Use its switch to enable it."
    end
    self.db.words[word] = true
    self.db.replies[word] = reply
    self:SettingsChanged()
    return true
end

function Bruh:RemoveWord(word)
    self.db.words[word] = nil
    self.db.replies[word] = nil
    self:SettingsChanged()
end

function Bruh:Initialize()
    self.debugEnabled = false
    if type(FoxyyBruhDB) ~= "table" then
        FoxyyBruhDB = {}
    end
    self.db = FoxyyBruhDB
    if type(self.db.enabled) ~= "boolean" then
        self.db.enabled = true
    end
    if type(self.db.chats) ~= "table" then
        self.db.chats = {}
    end
    if type(self.db.channels) ~= "table" then
        self.db.channels = {}
    end
    if type(self.db.manualOnly) ~= "table" then
        self.db.manualOnly = {}
    end
    manualOnly = self.db.manualOnly
    local pause = self.db.guildPause
    if type(pause) ~= "table" or type(pause.retryAt) ~= "number" then
        -- Older saves used a permanent manualOnly.GUILD flag without a timestamp.
        self.db.guildPause = manualOnly.GUILD == true and newGuildPause() or nil
    end
    manualOnly.GUILD = nil
    if type(self.db.words) ~= "table" then
        self.db.words = { bruh = true }
    end
    local previousReplies = type(self.db.replies) == "table" and self.db.replies or {}
    local words, replies, keys = {}, {}, {}
    for word, enabled in pairs(self.db.words) do
        if type(word) == "string" and type(enabled) == "boolean" then
            keys[#keys + 1] = word
        end
    end
    table.sort(keys)
    for _, oldWord in ipairs(keys) do
        local word, reply = self:NormalizeWord(oldWord)
        local replyKey, savedReply = self:NormalizeWord(previousReplies[oldWord])
        if replyKey == oldWord then
            word, reply = replyKey, savedReply
        end
        if word then
            words[word] = words[word] ~= false and self.db.words[oldWord]
            replies[word] = replies[word] or reply
        end
    end
    self.db.words, self.db.replies = words, replies
    for _, entry in ipairs(self.chatTypes) do
        if type(self.db.chats[entry[1]]) ~= "boolean" then
            self.db.chats[entry[1]] = true
        end
    end
end

function Bruh:ClearPending()
    self.pending = nil
    if self.HidePrompt then
        self:HidePrompt()
    end
end

function Bruh:PauseGuildReplies()
    local notify = not self.db.guildPause
    self.db.guildPause = newGuildPause()
    if notify then
        self:Print("Guild send failed. Guild replies are paused; /bruh status shows when they can retry.")
    end
end

function Bruh:DestinationAvailable(destination)
    if chatLocked() or not self.db or not self.db.enabled
        or not self.db.chats[destination.chatType] then
        return false
    end
    local chatType = destination.chatType
    if chatType == "GUILD" and guildRetryWait(self.db.guildPause) > 0 then
        return false
    end
    if chatType == "CHANNEL" then
        if self.db.channels[destination.channelKey] ~= true then
            return false
        end
        for _, channel in ipairs(self:GetChannels()) do
            if channel.key == destination.channelKey and not channel.disabled then
                destination.target = channel.id
                return true
            end
        end
        return false
    elseif chatType == "GUILD" or chatType == "OFFICER" then
        return IsInGuild and IsInGuild()
    elseif chatType == "PARTY" then
        return IsInGroup and IsInGroup(LE_PARTY_CATEGORY_HOME)
    elseif chatType == "RAID" then
        return IsInRaid and IsInRaid(LE_PARTY_CATEGORY_HOME)
    elseif chatType == "INSTANCE_CHAT" then
        return IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
    elseif chatType == "BN_WHISPER" then
        return battleNetSend() ~= nil
    end
    return true
end

function Bruh:OnCooldown(destination)
    local last = cooldowns[destination.key]
    return last ~= nil and GetTime() - last < COOLDOWN
end

function Bruh:ChainActive(destination, word)
    local last = chains[destination.key] and chains[destination.key][word]
    return last ~= nil and GetTime() - last < CHAIN_QUIET
end

function Bruh:TrackChain(destination, word)
    chains[destination.key] = chains[destination.key] or {}
    chains[destination.key][word] = GetTime()
end

function Bruh:ValidatePending()
    local pending = self.pending
    if pending and (GetTime() >= pending.expires
        or self.db.words[pending.word] ~= true
        or not self:DestinationAvailable(pending.destination)
        or self:OnCooldown(pending.destination)
        or self:ChainActive(pending.destination, pending.word)) then
        self:ClearPending()
    end
    return self.pending
end

function Bruh:SettingsChanged()
    self:ValidatePending()
    if self.RefreshOptions then
        self:RefreshOptions()
    end
end

function Bruh:PrintStatus()
    self:Print("Code revision: 1.1.6.")
    if GetBuildInfo then
        local version, build = GetBuildInfo()
        self:Print("Client: " .. tostring(version) .. " (build " .. tostring(build) .. ").")
    end
    self:Print((self.db.enabled and "Enabled" or "Disabled")
        .. "; 3-second cooldown; 6-second chain quiet period. /bruh opens settings.")
    if chatLocked() then
        self:Print("WoW chat restrictions: active. Automatic replies are paused.")
    else
        self:Print("WoW chat restrictions: clear.")
    end
    local inInstance, instanceType
    if IsInInstance then
        inInstance, instanceType = IsInInstance()
    end
    self:Print("Location: " .. (inInstance and (instanceType or "instance") or "open world")
        .. "; instance group detected: "
        .. ((IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) and "yes" or "no") .. ".")
    self:Print("Instance / battleground replies: "
        .. (self.db.chats.INSTANCE_CHAT and "enabled" or "disabled") .. ".")
    local guildMode = "automatic"
    if self.db.guildPause then
        local minutes = math.ceil(guildRetryWait(self.db.guildPause) / 60)
        if minutes > 0 then
            guildMode = string.format("paused (client blocked); retry in %dh %dm or on a new WoW build",
                math.floor(minutes / 60), minutes % 60)
        else
            guildMode = "ready to retry on the next eligible trigger"
        end
    end
    self:Print("Guild replies: " .. (self.db.chats.GUILD and "enabled" or "disabled")
        .. "; mode: " .. guildMode
        .. "; prompt: " .. (self.prompt and (self.prompt:IsShown() and "shown" or "hidden")
            or "not created") .. ".")
    local words = {}
    for _, word in ipairs(self:GetWords()) do
        if self.db.words[word] == true then
            words[#words + 1] = self:GetReply(word)
        end
    end
    self:Print("Enabled words: " .. (#words > 0 and table.concat(words, ", ") or "none") .. ".")
end

function Bruh:RequiresClick(destination)
    if destination.chatType == "GUILD" then
        return false
    end
    if manualOnly[destination.chatType] or destination.chatType == "CHANNEL" then
        return true
    end
    if destination.chatType == "SAY" or destination.chatType == "YELL" then
        return not IsInInstance or not IsInInstance()
    end
    return false
end

function Bruh:OfferReply(destination, word, expires)
    expires = expires or GetTime() + COOLDOWN
    if destination.chatType == "GUILD" or GetTime() >= expires or self.db.words[word] ~= true
        or not self:DestinationAvailable(destination) or self:OnCooldown(destination)
        or self:ChainActive(destination, word) then
        return false
    end
    if self:ValidatePending() then
        self:Debug("Skipped: another reply prompt is already pending.")
        return false
    end
    self.pending = { destination = destination, word = word, expires = expires }
    if self.ShowPrompt then
        self:ShowPrompt(destination.label, self:GetReply(word))
    end
    self:Debug("Click reply prepared for " .. destination.chatType .. ".")
    return true
end

function Bruh:OfferFailedReply(attempt)
    local key = attempt.destination.key
    if cooldowns[key] == attempt.time then
        cooldowns[key] = nil
    end
    local chain = chains[key]
    if attempt.chainTime and chain and chain[attempt.word] == attempt.chainTime then
        chain[attempt.word] = nil
    end
    if not attempt.fromClick then
        self:OfferReply(attempt.destination, attempt.word, attempt.time + COOLDOWN)
    end
end

function Bruh:Send(destination, word, fromClick)
    if self.db.words[word] ~= true
        or not self:DestinationAvailable(destination) or self:OnCooldown(destination)
        or self:ChainActive(destination, word) then
        return false
    end
    local send
    if destination.chatType == "BN_WHISPER" then
        send = battleNetSend()
    else
        send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    end
    if not send then
        if destination.chatType == "GUILD" then
            self:PauseGuildReplies()
        else
            self:Print("Chat sending is unavailable in this client.")
        end
        return false
    end
    -- Reserve before sending: chat events can be dispatched synchronously.
    local started = GetTime()
    cooldowns[destination.key] = started
    local target = destination.target
    if destination.chatType == "CHANNEL" then
        target = tostring(target)
    end
    local attempt = {
        chatType = destination.chatType, destination = destination,
        word = word, time = started, fromClick = fromClick,
    }
    local previousAttempt = lastAttempt
    lastAttempt = attempt
    self:Debug("Calling send for " .. destination.chatType .. ".")
    local ok, result
    if destination.chatType == "BN_WHISPER" then
        ok, result = pcall(send, target, self:GetReply(word))
    else
        ok, result = pcall(send, self:GetReply(word), destination.chatType, nil, target)
    end
    lastAttempt = previousAttempt
    attempt.finished = true
    recentAttempt = attempt
    local success = ok and result ~= false and not attempt.blocked
    self:Debug("Send returned: pcall=" .. tostring(ok) .. "; rejected="
        .. tostring(result == false) .. "; block event=" .. tostring(not not attempt.blocked) .. ".")
    if not ok and not isSecret(result) and type(result) == "string" then
        self:Debug("Send error: " .. result:gsub("|", "||"))
    end
    if not success and not attempt.blocked then
        if destination.chatType == "GUILD" then
            self:PauseGuildReplies()
        else
            manualOnly[destination.chatType] = true
            self:Print("Send failed. Future " .. destination.chatType
                .. " replies require a click; no automatic retry was queued.")
        end
    end
    if success then
        if destination.chatType == "GUILD" then
            self.db.guildPause = nil
        end
        self:TrackChain(destination, word)
        attempt.chainTime = chains[destination.key][word]
    else
        self:OfferFailedReply(attempt)
    end
    return success
end

function Bruh:SendPending()
    local pending = self:ValidatePending()
    if not pending then
        return false
    end
    self:ClearPending()
    return self:Send(pending.destination, pending.word, true)
end

function Bruh:HandleChat(event, ...)
    local chatType = eventTypes[event]
    if not chatType then
        return
    end
    self:Debug("Received " .. event .. ".")
    if not ready or chatLocked() then
        return self:Debug("Skipped: addon not ready or chat lockdown active.")
    end
    local message, sender = ...
    local guid = select(12, ...)
    if isSecret(message) or isSecret(sender) or isSecret(guid) then
        return self:Debug("Skipped: secret chat payload.")
    end
    if type(message) ~= "string" or type(sender) ~= "string" or sender == "" then
        return self:Debug("Skipped: missing message or sender.")
    end
    local word = self:NormalizeWord(message)
    if not word or self.db.words[word] ~= true then
        return self:Debug("Skipped: no enabled trigger matches the whole message.")
    end
    local destination = { chatType = chatType, key = chatType, label = chatType }
    if chatType == "BN_WHISPER" then
        local accountID = select(13, ...)
        if isSecret(accountID) or type(accountID) ~= "number"
            or accountID <= 0 or accountID ~= math.floor(accountID)
            or accountID == math.huge then
            return
        end
        destination.target = accountID
        destination.key = "BN_WHISPER:" .. accountID
        destination.label = "Battle.net whisper to " .. sender
    elseif chatType == "WHISPER" then
        destination.target = sender
        destination.key = "WHISPER:" .. fullName(sender)
        destination.label = "Whisper to " .. sender
    elseif chatType == "CHANNEL" then
        local id, name = select(8, ...), select(9, ...)
        if isSecret(id) or isSecret(name) or type(name) ~= "string" then
            return
        end
        for _, channel in ipairs(self:GetChannels()) do
            if channel.id == id and channel.key == channelKey(name) then
                destination.channelKey = channel.key
                destination.target = channel.id
                destination.key = "CHANNEL:" .. channel.key
                destination.label = channel.name
                break
            end
        end
        if not destination.channelKey then
            return
        end
    end
    local outgoing = event == "CHAT_MSG_WHISPER_INFORM"
        or event == "CHAT_MSG_BN_WHISPER_INFORM"
        or (chatType ~= "BN_WHISPER" and isSelf(sender, guid))
    if outgoing then
        self:TrackChain(destination, word)
        self:ValidatePending()
        return self:Debug("Skipped: own message or outgoing whisper.")
    end
    if self:ChainActive(destination, word) then
        self:TrackChain(destination, word)
        return self:Debug("Skipped: trigger chain needs six quiet seconds.")
    end
    if not self:DestinationAvailable(destination) then
        return self:Debug("Skipped: destination unavailable or disabled.")
    end
    if self:OnCooldown(destination) then
        return self:Debug("Skipped: destination on cooldown.")
    end
    if self:RequiresClick(destination) then
        self:OfferReply(destination, word)
    else
        self:Send(destination, word)
    end
end

local frame = CreateFrame("Frame")
Bruh.frame = frame
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("CHANNEL_UI_UPDATE")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("ADDON_ACTION_BLOCKED")
frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == addonName then
            Bruh:Initialize()
        end
    elseif event == "PLAYER_LOGIN" then
        if not Bruh.db then
            Bruh:Initialize()
        end
        ready = true
        for chatEvent in pairs(eventTypes) do
            if eventTypes[chatEvent] ~= "BN_WHISPER" or battleNetSend() then
                frame:RegisterEvent(chatEvent)
            end
        end
        if Bruh.CreateOptions then
            Bruh:CreateOptions()
        end
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local source, action = ...
        if not isSecret(source) and not isSecret(action) then
            Bruh:Debug(event .. ": source=" .. tostring(source):gsub("|", "||")
                .. "; function=" .. tostring(action):gsub("|", "||") .. ".")
        end
        -- Block notifications can arrive after the protected call returns.
        local attempt = lastAttempt
            or (recentAttempt and GetTime() - recentAttempt.time < COOLDOWN and recentAttempt)
        if source == addonName and attempt and not attempt.blocked and type(action) == "string"
            and (action == "UNKNOWN()" or action:find("SendChatMessage", 1, true)
                or action:find("SendWhisper", 1, true)) then
            attempt.blocked = true
            if attempt.chatType == "GUILD" then
                Bruh:PauseGuildReplies()
            else
                manualOnly[attempt.chatType] = true
                Bruh:Print("The client blocked chat sending. Future "
                    .. attempt.chatType .. " replies require a click.")
            end
            if attempt.finished then
                Bruh:OfferFailedReply(attempt)
            end
        end
    elseif eventTypes[event] then
        Bruh:HandleChat(event, ...)
    elseif Bruh.db then
        if event == "PLAYER_ENTERING_WORLD" then
            Bruh:ClearPending()
        end
        Bruh:SettingsChanged()
    end
end)

SLASH_FOXYYBRUH1 = "/bruh"
SlashCmdList.FOXYYBRUH = function(command)
    command = (command or ""):lower():match("^%s*(.-)%s*$")
    if not Bruh.db then
        return
    end
    if command == "on" or command == "off" then
        Bruh.db.enabled = command == "on"
        Bruh:SettingsChanged()
        Bruh:Print(command == "on" and "Enabled." or "Disabled.")
    elseif command == "status" then
        Bruh:PrintStatus()
    elseif command == "guild retry" then
        Bruh.db.guildPause = nil
        Bruh:Print("Guild sending pause cleared. The next enabled guild trigger will try normally."
            .. " No test message was sent.")
    elseif command == "debug" or command == "debug on" or command == "debug off" then
        if command == "debug" then
            Bruh.debugEnabled = not Bruh.debugEnabled
        else
            Bruh.debugEnabled = command == "debug on"
        end
        Bruh:Print("Diagnostic logging " .. (Bruh.debugEnabled and "enabled" or "disabled")
            .. ". No message text or sender names are logged.")
        if Bruh.debugEnabled then
            Bruh:PrintStatus()
        end
    elseif Bruh.OpenOptions then
        Bruh:OpenOptions()
    end
end
