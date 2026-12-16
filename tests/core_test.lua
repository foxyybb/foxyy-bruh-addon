local unpackValues = table.unpack or unpack
local tests = 0

local function equal(actual, expected, message)
    if actual ~= expected then
        error((message or "Unexpected value") .. ": expected "
            .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

local function widget(parent)
    local object = { parent = parent, scripts = {}, events = {}, shown = true, enabled = true }
    function object:SetScript(name, callback)
        self.scripts[name] = callback
    end
    function object:RegisterEvent(name)
        self.events[name] = true
    end
    function object:SetText(text)
        assert(type(text) == "string")
        self.text = text
    end
    function object:GetText()
        return self.text or ""
    end
    function object:SetChecked(checked)
        self.checked = checked
    end
    function object:GetChecked()
        return self.checked
    end
    function object:SetEnabled(enabled)
        self.enabled = enabled
    end
    function object:IsEnabled()
        return self.enabled
    end
    function object:Show()
        local wasShown = self.shown
        self.shown = true
        if not wasShown and self.scripts.OnShow then
            self.scripts.OnShow(self)
        end
    end
    function object:Hide()
        self.shown = false
    end
    function object:SetShown(shown)
        if shown then
            self:Show()
        else
            self:Hide()
        end
    end
    function object:IsShown()
        return self.shown
    end
    function object:CreateFontString()
        return widget(self)
    end
    function object:CreateTexture()
        return widget(self)
    end
    function object:SetHeight(height)
        self.height = height
    end
    function object:SetScrollChild(child)
        self.scrollChild = child
    end
    for _, method in ipairs({
        "SetPoint", "SetSize", "SetWidth", "SetJustifyH", "SetFrameStrata",
        "SetClampedToScreen", "SetBackdrop", "ClearAllPoints", "SetColorTexture",
        "SetAlpha", "SetAutoFocus", "SetMaxLetters", "ClearFocus", "SetTextColor",
        "SetWordWrap",
    }) do
        object[method] = function() end
    end
    return object
end

local function setup(saved, withOptions, legacy, withoutBattleNet, client)
    local env = {
        time = 0, sent = {}, logs = {}, widgets = {}, channels = {},
        client = client or { build = "71346", now = 1800000000 }, guildAttempts = 0,
        guild = true, party = true, raid = true, instanceGroup = true,
        instance = false, locked = false,
    }
    UIParent = widget()
    FoxyyBruhDB = saved
    SlashCmdList = {}
    LE_PARTY_CATEGORY_HOME = 1
    LE_PARTY_CATEGORY_INSTANCE = 2
    function CreateFrame(kind, name, parent, template)
        local frame = widget(parent)
        frame.kind, frame.name, frame.template = kind, name, template
        if kind == "CheckButton" then
            frame.Text = widget(frame)
        end
        env.widgets[#env.widgets + 1] = frame
        return frame
    end
    function GetTime()
        return env.time
    end
    function GetServerTime()
        return env.client.now
    end
    function GetBuildInfo()
        return "1.60.1", env.client.build
    end
    function UnitGUID()
        return "Player-Self"
    end
    function UnitFullName()
        return "Me", "HomeRealm"
    end
    UnitName = UnitFullName
    function GetNormalizedRealmName()
        return "HomeRealm"
    end
    GetRealmName = GetNormalizedRealmName
    function IsInGuild()
        return env.guild
    end
    function IsInGroup(category)
        if category == LE_PARTY_CATEGORY_INSTANCE then
            return env.instanceGroup
        end
        return env.party
    end
    function IsInRaid()
        return env.raid
    end
    function IsInInstance()
        return env.instance, env.instanceType
    end
    function GetChannelList()
        return unpackValues(env.channels)
    end
    local secret = {}
    env.secret = secret
    function issecretvalue(value)
        return value == secret
    end
    local function send(message, chatType, language, target)
        if chatType == "GUILD" then
            env.guildAttempts = env.guildAttempts + 1
        end
        if env.reentrant then
            local callback = env.reentrant
            env.reentrant = nil
            callback()
        end
        if env.fail then
            error("Simulated rejection")
        end
        if env.block then
            env.fire(env.blockEvent or "ADDON_ACTION_BLOCKED",
                "foxyy_bruh", env.blockAction or "C_ChatInfo.SendChatMessage()")
            return
        end
        if env.reject then
            return false
        end
        env.sent[#env.sent + 1] = {
            message = message, chatType = chatType, language = language, target = target,
        }
    end
    SendChatMessage = legacy and send or nil
    local function sendBattleNet(target, message)
        if env.fail then
            error("Simulated rejection")
        end
        if env.block then
            env.fire("ADDON_ACTION_BLOCKED", "foxyy_bruh", "C_BattleNet.SendWhisper()")
            return false
        end
        if env.reject then
            return false
        end
        env.sent[#env.sent + 1] = {
            message = message, chatType = "BN_WHISPER", target = target,
        }
        return true
    end
    C_BattleNet = not withoutBattleNet and not legacy and { SendWhisper = sendBattleNet } or nil
    BNSendWhisper = not withoutBattleNet and legacy and sendBattleNet or nil
    C_ChatInfo = {
        SendChatMessage = not legacy and send or nil,
        InChatMessagingLockdown = function()
            return env.locked
        end,
    }
    DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, text)
            env.logs[#env.logs + 1] = text
        end,
    }
    Settings = not legacy and {
        RegisterCanvasLayoutCategory = function(panel, name)
            env.registeredPanel = panel
            equal(name, "Foxyy Bruh")
            return { GetID = function() return 42 end }
        end,
        RegisterAddOnCategory = function(category)
            equal(category:GetID(), 42)
        end,
        OpenToCategory = function(id)
            env.openedCategory = id
        end,
    } or nil
    local addon = {}
    assert(loadfile("Unicode.lua"))("foxyy_bruh", addon)
    assert(loadfile("Core.lua"))("foxyy_bruh", addon)
    if withOptions then
        assert(loadfile("Options.lua"))("foxyy_bruh", addon)
    else
        function addon:ShowPrompt(destination, word)
            env.prompt = destination
            env.promptWord = word
        end
        function addon:HidePrompt()
            env.prompt = nil
        end
    end
    env.addon = addon
    function env.fire(event, ...)
        addon.frame.scripts.OnEvent(addon.frame, event, ...)
    end
    function env.chat(event, message, sender, guid, id, name)
        env.fire(event, message, sender or "Other-HomeRealm", "Common", "",
            "", "", 0, id or 0, name or "", 0, 1, guid)
    end
    function env.bn(event, message, accountID, sender)
        env.fire(event, message, sender or "Battle.net friend", "", "", "", "",
            0, 0, "", 0, 1, "", accountID)
    end
    env.fire("ADDON_LOADED", "foxyy_bruh")
    env.fire("PLAYER_LOGIN")
    return env, addon
end

local function test(name, callback)
    local ok, failure = pcall(callback)
    if not ok then
        io.stderr:write("FAIL: " .. name .. "\n" .. tostring(failure) .. "\n")
        os.exit(1)
    end
    tests = tests + 1
    print("PASS: " .. name)
end

test("exact matching and normalized lowercase response", function()
    local e = setup()
    for _, message in ipairs({
        "bruh!", "hey bruh", "That's crazy bruh", "bruh bruh", "bruhh", "", "bro",
    }) do
        e.chat("CHAT_MSG_GUILD", message)
    end
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_GUILD", " \tBRuH \n")
    equal(#e.sent, 1)
    equal(e.sent[1].message, "bruh")
    equal(e.sent[1].chatType, "GUILD")
end)

test("self identity starts a chain without blocking other conversations", function()
    local e = setup()
    e.chat("CHAT_MSG_GUILD", "bruh", "Me-HomeRealm", "Player-Self")
    e.chat("CHAT_MSG_GUILD", "bruh", "Me")
    e.chat("CHAT_MSG_GUILD", "bruh", "Me-HomeRealm", "")
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_GUILD", "bruh", "Me-OtherRealm")
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_PARTY", "bruh", "Me-OtherRealm")
    equal(#e.sent, 1)
end)

test("leader events normalize and cooldowns are per destination", function()
    local e = setup()
    e.chat("CHAT_MSG_PARTY_LEADER", "bruh")
    e.chat("CHAT_MSG_PARTY", "bruh")
    e.chat("CHAT_MSG_RAID_LEADER", "bruh")
    e.chat("CHAT_MSG_INSTANCE_CHAT_LEADER", "bruh")
    e.chat("CHAT_MSG_OFFICER", "bruh")
    equal(#e.sent, 4)
    equal(e.sent[1].chatType, "PARTY")
    equal(e.sent[2].chatType, "RAID")
    equal(e.sent[3].chatType, "INSTANCE_CHAT")
    e.time = 2.999
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(#e.sent, 4)
    e.time = 3
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(#e.sent, 4)
    e.time = 9
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(#e.sent, 5)
end)

test("whispers remain private and have independent sender cooldowns", function()
    local e = setup()
    e.chat("CHAT_MSG_WHISPER", "bruh", "Alice-Elsewhere")
    e.chat("CHAT_MSG_WHISPER", "bruh", "Alice-Elsewhere")
    e.chat("CHAT_MSG_WHISPER", "bruh", "Bob-Elsewhere")
    equal(#e.sent, 2)
    equal(e.sent[1].chatType, "WHISPER")
    equal(e.sent[1].target, "Alice-Elsewhere")
    equal(e.sent[2].target, "Bob-Elsewhere")
    e.chat("CHAT_MSG_WHISPER_INFORM", "bruh", "Alice-Elsewhere")
    e.chat("CHAT_MSG_BN_WHISPER", "bruh")
    e.chat("CHAT_MSG_COMMUNITIES_CHANNEL", "bruh")
    e.chat("CHAT_MSG_ADDON", "bruh")
    e.chat("CHAT_MSG_SYSTEM", "bruh")
    equal(#e.sent, 2)
end)

test("settings preserve explicit choices and drop disabled triggers", function()
    local e, a = setup({
        enabled = false, chats = { GUILD = false }, channels = { trade = false },
    })
    equal(a.db.enabled, false)
    equal(a.db.chats.GUILD, false)
    equal(a.db.chats.PARTY, true)
    equal(a.db.channels.trade, false)
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(#e.sent, 0)
    a.db.enabled = true
    e.chat("CHAT_MSG_GUILD", "bruh")
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(#e.sent, 1)
    SlashCmdList.FOXYYBRUH("off")
    equal(a.db.enabled, false)
    SlashCmdList.FOXYYBRUH("on")
    equal(a.db.enabled, true)
end)

test("pending prompts keep the first trigger, expire, and never retry", function()
    local e, a = setup()
    e.chat("CHAT_MSG_SAY", "bruh")
    equal(#e.sent, 0)
    equal(e.prompt, "SAY")
    e.chat("CHAT_MSG_YELL", "bruh")
    equal(e.prompt, "SAY")
    e.time = 3
    equal(a:SendPending(), false)
    equal(e.prompt, nil)
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_YELL", "bruh")
    equal(e.prompt, "YELL")
    equal(a:SendPending(), true)
    equal(#e.sent, 1)
    equal(e.sent[1].chatType, "YELL")
    e.time = 4
    e.chat("CHAT_MSG_YELL", "bruh")
    equal(e.prompt, nil)
    e.time = 6
    e.chat("CHAT_MSG_YELL", "bruh")
    equal(e.prompt, nil)
    e.time = 12
    e.chat("CHAT_MSG_YELL", "bruh")
    equal(e.prompt, "YELL")
    a:ClearPending()
    equal(a:SendPending(), false)
end)

test("say/yell automate only inside an instance", function()
    local e = setup()
    e.instance = true
    e.chat("CHAT_MSG_SAY", "bruh")
    e.chat("CHAT_MSG_YELL", "bruh")
    equal(#e.sent, 2)
    equal(e.prompt, nil)
end)

test("channel renumbering keeps identity and per-channel cooldowns", function()
    local e, a = setup({ channels = { general = true, trade = true } })
    e.channels = { 1, "General", false, 2, "Trade", false }
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 1, "General")
    equal(#e.sent, 0)
    e.channels = { 1, "Trade", false, 5, "General", false }
    equal(a:SendPending(), true)
    equal(e.sent[1].target, "5")
    equal(e.sent[1].chatType, "CHANNEL")
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 5, "General")
    equal(e.prompt, nil)
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 1, "Trade")
    equal(e.prompt, "Trade")
    a:SendPending()
    equal(e.sent[2].target, "1")
    e.time = 6
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 5, "General")
    equal(e.prompt, "General")
end)

test("disabled, mismatched, or departed channels cannot send", function()
    local e, a = setup({ channels = { general = true, trade = false, localdefense = true } })
    e.channels = { 1, "General", false, 2, "Trade", false, 3, "LocalDefense", true }
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 1, "Trade")
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 2, "Trade")
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 3, "LocalDefense")
    equal(e.prompt, nil)
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 1, "General")
    e.channels = { 1, "Unrelated", false }
    equal(a:SendPending(), false)
    equal(#e.sent, 0)
end)

test("settings and world changes invalidate pending prompts", function()
    local e, a = setup()
    e.chat("CHAT_MSG_SAY", "bruh")
    a.db.chats.SAY = false
    a:SettingsChanged()
    equal(e.prompt, nil)
    equal(a:SendPending(), false)
    a.db.chats.SAY = true
    e.chat("CHAT_MSG_SAY", "bruh")
    e.fire("PLAYER_ENTERING_WORLD")
    equal(e.prompt, nil)
    e.chat("CHAT_MSG_SAY", "bruh")
    SlashCmdList.FOXYYBRUH("off")
    equal(e.prompt, nil)
end)

test("membership changes prevent group sends", function()
    local e = setup()
    e.guild, e.party, e.raid, e.instanceGroup = false, false, false, false
    for _, event in ipairs({
        "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY",
        "CHAT_MSG_RAID", "CHAT_MSG_INSTANCE_CHAT",
    }) do
        e.chat(event, "bruh")
    end
    equal(#e.sent, 0)
end)

test("lockdown and secret payloads are never inspected or echoed", function()
    local e, a = setup()
    e.locked = true
    e.chat("CHAT_MSG_GUILD", "bruh")
    e.locked = false
    e.chat("CHAT_MSG_GUILD", e.secret)
    e.chat("CHAT_MSG_GUILD", "bruh", e.secret)
    e.chat("CHAT_MSG_GUILD", "bruh", nil, e.secret)
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_SAY", "bruh")
    e.locked = true
    equal(a:SendPending(), false)
    equal(e.prompt, nil)
end)

test("synchronous events cannot reenter the same destination", function()
    local e = setup()
    e.reentrant = function()
        e.chat("CHAT_MSG_GUILD", "bruh")
    end
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 1)
end)

test("failed sends switch to manual without automatic retries", function()
    local e, a = setup()
    e.fail = true
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(#e.logs, 1)
    equal(#e.sent, 0)
    e.time = 3
    e.fail = false
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(e.prompt, "PARTY")
    equal(#e.sent, 0)
    equal(a:SendPending(), true)
    equal(#e.sent, 1)
end)

test("protected-action events switch subsequent sends to manual", function()
    local e, a = setup()
    e.block = true
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(#e.sent, 0)
    equal(#e.logs, 1)
    e.time = 3
    e.block = false
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(e.prompt, "PARTY")
    a:SendPending()
    equal(#e.sent, 1)
end)

test("unknown protected sends require a click and remember it after reload", function()
    for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        local e, a = setup(nil, true)
        e.block, e.blockAction, e.blockEvent = true, "UNKNOWN()", event
        e.chat("CHAT_MSG_PARTY", "bruh")
        equal(#e.sent, 0)
        equal(#e.logs, 1)
        equal(a.db.manualOnly.PARTY, true)
        e.block = false
        e.time = 3
        e.chat("CHAT_MSG_PARTY", "bruh")
        equal(a.prompt:IsShown(), true)
        equal(#e.sent, 0)
        a.promptSend.scripts.OnClick(a.promptSend)
        equal(#e.sent, 1)

        local reloaded, restored = setup(a.db, true)
        reloaded.chat("CHAT_MSG_PARTY", "bruh")
        equal(#reloaded.sent, 0)
        equal(restored.prompt:IsShown(), true)
        restored.promptSend.scripts.OnClick(restored.promptSend)
        equal(#reloaded.sent, 1)
        reloaded.chat("CHAT_MSG_GUILD", "bruh")
        equal(#reloaded.sent, 2)
    end
end)

test("guild failures back off across reloads, retry once, and recover without prompts", function()
    local week = 7 * 24 * 60 * 60
    for _, failure in ipairs({ "block", "fail", "reject" }) do
        local e, a = setup(nil, true)
        e[failure], e.blockAction = true, "UNKNOWN()"
        e.chat("CHAT_MSG_GUILD", "bruh")
        equal(#e.sent, 0)
        equal(a.prompt:IsShown(), false)
        equal(a.pending, nil)
        equal(a:RequiresClick({ chatType = "GUILD" }), false)
        equal(a:OnCooldown({ key = "GUILD" }), false)
        equal(a:ChainActive({ key = "GUILD" }, "bruh"), false)
        e[failure] = false
        e.time = 6
        e.chat("CHAT_MSG_GUILD", "bruh")
        equal(#e.sent, 0)
        equal(#e.logs, 1)
        e.chat("CHAT_MSG_PARTY", "bruh")
        equal(#e.sent, 1)
        equal(e.sent[1].chatType, "PARTY")
        local blockedAt = e.client.now
        e.client.now = blockedAt + week - 1
        local reloaded, restored = setup(a.db, true, nil, nil, e.client)
        reloaded.chat("CHAT_MSG_GUILD", "bruh")
        equal(reloaded.guildAttempts, 0)
        equal(restored.prompt:IsShown(), false)
        reloaded.chat("CHAT_MSG_PARTY", "bruh")
        equal(#reloaded.sent, 1)

        e.client.now = blockedAt + week
        reloaded[failure] = true
        reloaded.chat("CHAT_MSG_GUILD", "bruh")
        reloaded.chat("CHAT_MSG_GUILD", "bruh")
        equal(reloaded.guildAttempts, 1)
        equal(#reloaded.sent, 1)
        equal(restored.prompt:IsShown(), false)
        reloaded[failure] = false
        e.client.now = blockedAt + 2 * week - 1
        reloaded.chat("CHAT_MSG_GUILD", "bruh")
        equal(reloaded.guildAttempts, 1)
        e.client.now = blockedAt + 2 * week
        reloaded.chat("CHAT_MSG_GUILD", "bruh")
        equal(reloaded.sent[2].chatType, "GUILD")
        reloaded.time = 6
        reloaded.chat("CHAT_MSG_GUILD", "bruh")
        equal(reloaded.sent[3].chatType, "GUILD")
        equal(restored.db.guildPause, nil)
    end
end)

test("a missing guild send API pauses until a later eligible trigger can send", function()
    local e, a = setup(nil, true)
    local send = C_ChatInfo.SendChatMessage
    C_ChatInfo.SendChatMessage = nil
    e.chat("CHAT_MSG_GUILD", "bruh")
    C_ChatInfo.SendChatMessage = send
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(e.guildAttempts, 0)
    equal(a.prompt:IsShown(), false)
    e.client.now = e.client.now + 7 * 24 * 60 * 60
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(e.sent[1].chatType, "GUILD")
end)

test("legacy guild pauses retry on a new build, only on a fresh eligible guild trigger", function()
    local e, a = setup({ manualOnly = { GUILD = true, PARTY = true } }, true)
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(e.guildAttempts, 0)
    e.client.build = "71347"
    local updated, restored = setup(a.db, true, nil, nil, e.client)
    updated.fire("PLAYER_ENTERING_WORLD")
    SlashCmdList.FOXYYBRUH("status")
    assert(table.concat(updated.logs, "\n"):find("ready to retry", 1, true))
    restored.db.chats.GUILD = false
    updated.chat("CHAT_MSG_GUILD", "bruh")
    restored.db.chats.GUILD = true
    updated.locked = true
    updated.chat("CHAT_MSG_GUILD", "bruh")
    updated.locked = false
    updated.chat("CHAT_MSG_GUILD", "not a trigger")
    equal(updated.guildAttempts, 0)
    updated.chat("CHAT_MSG_GUILD", "bruh")
    equal(#updated.sent, 1)
    equal(updated.sent[1].chatType, "GUILD")
    equal(restored.db.manualOnly.PARTY, true)
    equal(restored.prompt:IsShown(), false)
end)

test("other blocked chats immediately offer a reply without a failed-send cooldown", function()
    local e, a = setup(nil, true)
    e.block, e.blockAction = true, "UNKNOWN()"
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(a.prompt:IsShown(), true)
    a.prompt.scripts.OnUpdate(a.prompt, 0.1)
    equal(a.prompt:IsShown(), true)
    e.block = false
    a.promptSend.scripts.OnClick(a.promptSend)
    equal(#e.sent, 1)
    equal(e.sent[1].chatType, "PARTY")
    equal(a:OnCooldown({ key = "PARTY" }), true)
end)

test("a rejected click does not retry or reopen its own reply prompt", function()
    local e, a = setup(nil, true)
    e.block, e.blockAction = true, "UNKNOWN()"
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(a.prompt:IsShown(), true)
    a.promptSend.scripts.OnClick(a.promptSend)
    equal(a.prompt:IsShown(), false)
    equal(a.pending, nil)
    equal(#e.sent, 0)
    equal(#e.logs, 2)
end)

test("unrelated protected actions do not change chat sending mode", function()
    local e, a = setup()
    e.reentrant = function()
        e.fire("ADDON_ACTION_BLOCKED", "AnotherAddon", "UNKNOWN()")
        e.fire("ADDON_ACTION_BLOCKED", "foxyy_bruh", "UnrelatedFunction()")
    end
    e.chat("CHAT_MSG_GUILD", "bruh")
    e.time = 3
    e.fire("ADDON_ACTION_BLOCKED", "foxyy_bruh", "UNKNOWN()")
    e.fire("ADDON_ACTION_BLOCKED", "foxyy_bruh", "C_ChatInfo.SendChatMessage()")
    equal(a.db.guildPause, nil)
    equal(#e.logs, 0)
    e.time = 6
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 2)
    equal(e.prompt, nil)
end)

test("delayed unknown blocks undo chain suppression and enable a party reply button", function()
    local e, a = setup(nil, true)
    e.chat("CHAT_MSG_PARTY", "bruh")
    e.time = 0.1
    e.fire("ADDON_ACTION_BLOCKED", "foxyy_bruh", "UNKNOWN()")
    equal(a.db.manualOnly.PARTY, true)
    equal(a:ChainActive({ key = "PARTY" }, "bruh"), false)
    equal(a.prompt:IsShown(), true)
    equal(a.pending.expires, 3)
    equal(#e.logs, 1)
    e.fire("ADDON_ACTION_BLOCKED", "foxyy_bruh", "UNKNOWN()")
    equal(#e.logs, 1)
    e.time = 3
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(a.prompt:IsShown(), true)
    local sent = #e.sent
    a.promptSend.scripts.OnClick(a.promptSend)
    equal(#e.sent, sent + 1)
    equal(e.sent[#e.sent].chatType, "PARTY")
end)

test("delayed guild blocks never create a click prompt", function()
    local e, a = setup(nil, true)
    e.chat("CHAT_MSG_GUILD", "bruh")
    e.time = 0.1
    e.fire("ADDON_ACTION_BLOCKED", "foxyy_bruh", "UNKNOWN()")
    assert(a.db.guildPause)
    equal(a:ChainActive({ key = "GUILD" }, "bruh"), false)
    equal(a.prompt:IsShown(), false)
    equal(a.pending, nil)
end)

test("diagnostics identify paused guild replies without logging chat contents", function()
    local e, a = setup({ manualOnly = { GUILD = true } }, true)
    SlashCmdList.FOXYYBRUH("debug")
    local status = table.concat(e.logs, "\n")
    assert(status:find("Code revision: 1.1.6.", 1, true))
    assert(status:find("Guild replies: enabled; mode: paused (client blocked); retry in", 1, true))
    e.logs = {}
    e.chat("CHAT_MSG_GUILD", "private non-trigger text", "PrivateSender")
    e.chat("CHAT_MSG_GUILD", "bruh", "PrivateSender")
    local output = table.concat(e.logs, "\n")
    assert(output:find("no enabled trigger matches", 1, true))
    assert(output:find("destination unavailable or disabled", 1, true))
    assert(not output:find("private non-trigger text", 1, true))
    assert(not output:find("PrivateSender", 1, true))
    equal(a.prompt:IsShown(), false)
    SlashCmdList.FOXYYBRUH("debug")
    e.logs = {}
    e.chat("CHAT_MSG_GUILD", "non-trigger")
    equal(#e.logs, 0)
end)

test("debug off is idempotent and diagnostics are disabled after reload", function()
    local e, a = setup()
    equal(a.debugEnabled, false)
    SlashCmdList.FOXYYBRUH("debug off")
    SlashCmdList.FOXYYBRUH("debug off")
    equal(a.debugEnabled, false)
    SlashCmdList.FOXYYBRUH("debug on")
    SlashCmdList.FOXYYBRUH("debug on")
    equal(a.debugEnabled, true)
    SlashCmdList.FOXYYBRUH("debug off")
    e.logs = {}
    e.chat("CHAT_MSG_GUILD", "unmatched message")
    equal(#e.logs, 0)
    SlashCmdList.FOXYYBRUH("debug on")
    local reloaded, restored = setup(a.db)
    equal(restored.debugEnabled, false)
    reloaded.chat("CHAT_MSG_GUILD", "unmatched message")
    equal(#reloaded.logs, 0)
end)

test("guild retry clears only its sending pause without sending or enabling disabled chats", function()
    local e, a = setup({
        manualOnly = { GUILD = true, PARTY = true },
        chats = { GUILD = false },
    }, true)
    SlashCmdList.FOXYYBRUH("guild retry")
    equal(a.db.guildPause, nil)
    equal(a.db.manualOnly.PARTY, true)
    equal(a.db.chats.GUILD, false)
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 0)
    a.db.chats.GUILD = true
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 1)
    equal(e.sent[1].chatType, "GUILD")
    equal(a.prompt:IsShown(), false)
end)

test("a guild retry that is still blocked pauses again without a prompt or repeated sends", function()
    local e, a = setup({ manualOnly = { GUILD = true } }, true)
    SlashCmdList.FOXYYBRUH("guild retry")
    e.block = true
    e.chat("CHAT_MSG_GUILD", "bruh")
    assert(a.db.guildPause)
    equal(a.pending, nil)
    equal(a.prompt:IsShown(), false)
    local logs = #e.logs
    e.time = 6
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.logs, logs)
    equal(#e.sent, 0)
end)

test("settings UI toggles, channel refresh, and real button handler", function()
    local e, a = setup({ channels = { general = true, trade = true } }, true)
    SlashCmdList.FOXYYBRUH("")
    equal(e.openedCategory, 42)
    e.channels = { 1, "General", false, 2, "Trade", false }
    e.fire("CHANNEL_UI_UPDATE")
    local trade = a.channelButtons[2]
    trade:SetChecked(false)
    trade.scripts.OnClick(trade)
    equal(a.db.channels.trade, false)
    e.channels = { 1, "Trade", false, 2, "General", false }
    e.fire("CHANNEL_UI_UPDATE")
    equal(a.channelButtons[1].checked, false)
    equal(a.channelButtons[2].checked, true)
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 2, "General")
    equal(a.prompt:IsShown(), true)
    a.promptSend.scripts.OnClick(a.promptSend)
    equal(a.prompt:IsShown(), false)
    equal(e.sent[1].target, "2")
    a.master:SetChecked(false)
    a.master.scripts.OnClick(a.master)
    equal(a.db.enabled, false)
    equal(a.chatButtons.GUILD.enabled, false)
end)

test("UI expiry clears prompt without a chat event", function()
    local e, a = setup(nil, true)
    e.chat("CHAT_MSG_SAY", "bruh")
    e.time = 3
    a.prompt.scripts.OnUpdate(a.prompt, 0.1)
    equal(a.prompt:IsShown(), false)
    equal(a.pending, nil)
    equal(#e.sent, 0)
end)

test("legacy send and standalone settings fallback", function()
    local e, a = setup(nil, true, true)
    SlashCmdList.FOXYYBRUH("")
    equal(a.panel:IsShown(), true)
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 1)
    SlashCmdList.FOXYYBRUH("")
    equal(a.panel:IsShown(), false)
end)

test("custom triggers match exactly, preserve case, and share cooldowns", function()
    local e, a = setup()
    equal(a:AddWord("  LoL  "), true)
    e.chat("CHAT_MSG_GUILD", "hey lol")
    e.chat("CHAT_MSG_GUILD", "lol!")
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_GUILD", " LOL ")
    equal(e.sent[1].message, "LoL")
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 1)
    e.time = 3
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(e.sent[2].message, "bruh")
end)

test("trigger validation rejects blanks, controls, escapes, overlength and duplicates", function()
    local _, a = setup()
    for _, word in ipairs({ "", "  ", "a\nb", "a\001b", "|cff00ff00hi", string.rep("a", 256) }) do
        local ok, message = a:AddWord(word)
        equal(ok, false)
        assert(message)
    end
    a.db.words.bruh = false
    equal(a:AddWord(" BRUH "), false)
    equal(a.db.words.bruh, false)
    equal(a:AddWord("bruh!"), true)
end)

test("existing saves gain bruh but disabled or removed words stay that way", function()
    local _, migrated = setup({ enabled = false, chats = { GUILD = false } })
    equal(migrated.db.words.bruh, true)
    equal(migrated.db.enabled, false)
    equal(migrated.db.chats.GUILD, false)
    local e, a = setup({ words = { bruh = false, lol = true } })
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 0)
    a:RemoveWord("bruh")
    local saved = a.db
    local reloaded, restored = setup(saved)
    equal(restored.db.words.bruh, nil)
    reloaded.chat("CHAT_MSG_GUILD", "bruh")
    reloaded.chat("CHAT_MSG_GUILD", "lol")
    equal(#reloaded.sent, 1)
    equal(reloaded.sent[1].message, "lol")
    restored:RemoveWord("lol")
    local empty, emptyAddon = setup(restored.db)
    equal(#emptyAddon:GetWords(), 0)
    empty.chat("CHAT_MSG_GUILD", "bruh")
    equal(#empty.sent, 0)
end)

test("restricted prompts send the matched word and invalidate disabled or removed words", function()
    local e, a = setup()
    a:AddWord("lol")
    e.chat("CHAT_MSG_SAY", "LOL")
    equal(e.promptWord, "lol")
    a:SendPending()
    equal(e.sent[1].message, "lol")
    e.time = 6
    e.chat("CHAT_MSG_SAY", "lol")
    a.db.words.lol = false
    a:SettingsChanged()
    equal(a.pending, nil)
    equal(a:SendPending(), false)
    a.db.words.lol = true
    e.chat("CHAT_MSG_SAY", "lol")
    a:RemoveWord("lol")
    equal(a.pending, nil)
    equal(a:SendPending(), false)
    equal(#e.sent, 1)
end)

test("word UI adds, switches and removes rows including bruh", function()
    local e, a = setup(nil, true)
    a.wordInput:SetText(" LoL ")
    a.addWordButton.scripts.OnClick(a.addWordButton)
    equal(a.db.words.lol, true)
    equal(a.wordInput:GetText(), "")
    equal(a.wordRows[1].word, "bruh")
    local bruhSwitch = a.wordRows[1].toggle
    bruhSwitch:SetChecked(false)
    bruhSwitch.scripts.OnClick(bruhSwitch)
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 0)
    a.wordInput:SetText("BRUH")
    a.wordInput.scripts.OnEnterPressed(a.wordInput)
    assert(a.wordError:GetText() ~= "")
    equal(a.db.words.bruh, false)
    a.wordRows[1].remove.scripts.OnClick(a.wordRows[1].remove)
    equal(a.db.words.bruh, nil)
    equal(a.wordRows[1].word, "lol")
    local lolSwitch = a.wordRows[1].toggle
    lolSwitch:SetChecked(false)
    lolSwitch.scripts.OnClick(lolSwitch)
    equal(a.db.words.lol, false)
    lolSwitch:SetChecked(true)
    lolSwitch.scripts.OnClick(lolSwitch)
    e.chat("CHAT_MSG_WHISPER", "LOL", "Alice-Elsewhere")
    equal(e.sent[1].message, "LoL")
    equal(e.sent[1].target, "Alice-Elsewhere")
    a.wordRows[1].remove.scripts.OnClick(a.wordRows[1].remove)
    equal(a.emptyWords:IsShown(), true)
    equal(a.wordRows[1].toggle:IsShown(), false)
    a.wordInput:SetText("bruh")
    a.wordInput.scripts.OnEnterPressed(a.wordInput)
    equal(a.db.words.bruh, true)
    equal(a.emptyWords:IsShown(), false)
end)

test("numbered channels default off, including channels 2, 4 and 5", function()
    local e, a = setup(nil, true)
    e.channels = { 2, "Trade", false, 4, "Services", false, 5, "LookingForGroup", false }
    e.fire("CHANNEL_UI_UPDATE")
    for index, name in ipairs({ "Trade", "Services", "LookingForGroup" }) do
        local id = e.channels[(index - 1) * 3 + 1]
        equal(a.channelButtons[index]:GetChecked(), false)
        e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, id, name)
        equal(a.pending, nil)
    end
    equal(#e.sent, 0)
    local trade = a.channelButtons[1]
    assert(trade:IsEnabled())
    trade:SetChecked(true)
    trade.scripts.OnClick(trade)
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 2, "Trade")
    assert(a.pending)
    trade:SetChecked(false)
    trade.scripts.OnClick(trade)
    equal(a.pending, nil)
    equal(a.db.channels.trade, false)
end)

test("unavailable channels can be switched off even with parent controls disabled", function()
    local e, a = setup({
        enabled = false,
        chats = { CHANNEL = false },
        channels = { trade = true, services = true, lookingforgroup = true },
    }, true)
    e.channels = { 2, "Trade", true, 4, "Services", true, 5, "LookingForGroup", true }
    e.fire("CHANNEL_UI_UPDATE")
    for _, button in ipairs(a.channelButtons) do
        equal(button:GetChecked(), true)
        assert(button:IsEnabled())
        button:SetChecked(false)
        button.scripts.OnClick(button)
        equal(a.db.channels[button.channelKey], false)
        equal(button:GetChecked(), false)
    end
    local saved = a.db
    local reloaded, restored = setup(saved, true)
    reloaded.channels = { 1, "Trade", false, 5, "Services", false, 2, "LookingForGroup", false }
    reloaded.fire("CHANNEL_UI_UPDATE")
    for _, button in ipairs(restored.channelButtons) do
        equal(button:GetChecked(), false)
    end
end)

test("editing unavailable channels does not bypass send availability", function()
    local e, a = setup(nil, true)
    e.channels = { 2, "Trade", true }
    e.fire("CHANNEL_UI_UPDATE")
    local trade = a.channelButtons[1]
    assert(trade:IsEnabled())
    trade:SetChecked(true)
    trade.scripts.OnClick(trade)
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 2, "Trade")
    equal(a.pending, nil)
    e.channels = { 2, "Trade", false }
    e.chat("CHAT_MSG_CHANNEL", "bruh", nil, nil, 2, "Trade")
    assert(a.pending)
end)

test("battleground instance chat works without a home party when unrestricted", function()
    local e = setup()
    e.instance, e.instanceType = true, "pvp"
    e.party, e.raid, e.instanceGroup = false, false, true
    e.chat("CHAT_MSG_INSTANCE_CHAT_LEADER", "bruh")
    equal(#e.sent, 1)
    equal(e.sent[1].chatType, "INSTANCE_CHAT")
end)

test("battleground lockdown blocks replies and does not delay recovery", function()
    local e = setup()
    e.instance, e.instanceType, e.locked = true, "pvp", true
    e.chat("CHAT_MSG_INSTANCE_CHAT", "bruh")
    e.chat("CHAT_MSG_SAY", "bruh")
    equal(#e.sent, 0)
    equal(e.prompt, nil)
    e.locked = false
    e.chat("CHAT_MSG_INSTANCE_CHAT", "bruh")
    equal(#e.sent, 1)
    equal(e.sent[1].chatType, "INSTANCE_CHAT")
end)

test("status exposes battleground restrictions and relevant settings without sending", function()
    local e, a = setup({ words = { bruh = false, lol = true }, chats = { INSTANCE_CHAT = false } })
    e.instance, e.instanceType, e.locked = true, "pvp", true
    e.instanceGroup = false
    SlashCmdList.FOXYYBRUH("status")
    local output = table.concat(e.logs, "\n")
    assert(output:find("Automatic replies are paused", 1, true))
    assert(output:find("Location: pvp; instance group detected: no", 1, true))
    assert(output:find("Instance / battleground replies: disabled", 1, true))
    assert(output:find("Enabled words: lol.", 1, true))
    equal(#e.sent, 0)
    e.logs = {}
    e.locked, e.instanceGroup = false, true
    a.db.chats.INSTANCE_CHAT = true
    SlashCmdList.FOXYYBRUH("status")
    output = table.concat(e.logs, "\n")
    assert(output:find("WoW chat restrictions: clear", 1, true))
    assert(output:find("instance group detected: yes", 1, true))
    assert(output:find("Instance / battleground replies: enabled", 1, true))
    equal(#e.sent, 0)
end)

test("phrases match only the entire message and preserve configured capitalization", function()
    local e, a = setup()
    equal(a:AddWord("  Speaking of AQ, we should  "), true)
    for _, message in ipairs({
        "Speaking", "AQ", "we should", "Speaking of AQ, we should go",
        "Speaking of AQ, we should!", "Hey Speaking of AQ, we should",
    }) do
        e.chat("CHAT_MSG_GUILD", message)
    end
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_GUILD", " speaking OF aq, WE SHOULD ")
    equal(#e.sent, 1)
    equal(e.sent[1].message, "Speaking of AQ, we should")
end)

test("Unicode whitespace and zero-width formatting normalize consistently", function()
    local e, a = setup()
    equal(a:AddWord("Speaking of AQ"), true)
    for _, space in ipairs({
        " ", "\t", "\194\133", "\194\160", "\225\154\128",
        "\226\128\128", "\226\128\137", "\226\128\138",
        "\226\128\175", "\226\129\159", "\227\128\128",
    }) do
        equal(a:NormalizeWord(space .. "BRUH" .. space), "bruh")
        equal(a:NormalizeWord("Speaking" .. space .. space .. "of" .. space .. "AQ"),
            "speaking of aq")
    end
    equal(a:AddWord("Speaking\194\160of AQ"), false)
    e.chat("CHAT_MSG_GUILD", "\239\187\191Speaking\194\160of\226\128\175AQ\226\128\139")
    equal(#e.sent, 1)
    equal(e.sent[1].message, "Speaking of AQ")
    equal(a:NormalizeWord("br\226\128\139uh"), "bruh")
    equal(a:NormalizeWord("br\226\129\160uh"), "bruh")
end)

test("accented Latin case and canonical forms match without removing accents", function()
    local e, a = setup()
    equal(a:AddWord("Café"), true)
    equal(a:AddWord("CAFE\204\129"), false)
    e.chat("CHAT_MSG_GUILD", "cafe")
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_GUILD", "CAFE\204\129")
    equal(#e.sent, 1)
    equal(e.sent[1].message, "Café")
    equal(a:NormalizeWord("ŁÓDŹ"), a:NormalizeWord("łódź"))
    equal(a:NormalizeWord("Ậ"), a:NormalizeWord("A\204\130\204\163"))
    equal(a:NormalizeWord("Straße"), "strasse")
    equal(a:NormalizeWord("STRAẞE"), "strasse")
    equal(a:NormalizeWord("Å"), a:NormalizeWord("Å"))
end)

test("invalid UTF-8, internal line breaks and unsafe controls are rejected", function()
    local _, a = setup()
    for _, text in ipairs({
        "\128", "\192\175", "\224\128\128", "\237\160\128",
        "\244\144\128\128", "\245\128\128\128", "\195",
        "a\000b", "a\127b", "a\194\128b", "a\nb", "a\rb",
        "a\226\128\168b", "a\226\128\169b", "a|b",
        "\226\128\139\239\187\191",
    }) do
        equal(a:NormalizeWord(text), nil)
    end
end)

test("long triggers respect byte limits and expanded Unicode keys survive reload", function()
    local e, a = setup()
    local phrase = "Speaking of AQ, " .. string.rep("a", 239)
    equal(#phrase, 255)
    equal(a:AddWord(phrase), true)
    e.chat("CHAT_MSG_GUILD", phrase .. "!")
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_GUILD", phrase)
    equal(e.sent[1].message, phrase)
    local accented = string.rep("é", 127) .. "a"
    equal(#accented, 255)
    equal(a:AddWord(accented), true)
    equal(a:AddWord(string.rep("é", 128)), false)
    local key = a:NormalizeWord(accented)
    assert(#key > 255)
    local reloaded, restored = setup(a.db)
    equal(restored.db.words[key], true)
    reloaded.chat("CHAT_MSG_GUILD", string.rep("É", 127) .. "A")
    equal(reloaded.sent[1].message, accented)
end)

test("trigger migration preserves disabled collisions, reply casing and removals", function()
    local _, a = setup({ words = { ["CAFÉ"] = true, ["café"] = false } })
    local key = a:NormalizeWord("Café")
    equal(a.db.words[key], false)
    equal(#a:GetWords(), 1)
    equal(a:AddWord("LoL"), true)
    local e, restored = setup(a.db)
    e.chat("CHAT_MSG_GUILD", "LOL")
    equal(e.sent[1].message, "LoL")
    restored:RemoveWord(key)
    local _, final = setup(restored.db)
    equal(final.db.words[key], nil)
    equal(final.db.replies[key], nil)
end)

test("own chains wait for six quiet seconds and repetitions extend suppression", function()
    local e, a = setup()
    a:AddWord("lol")
    e.chat("CHAT_MSG_GUILD", "BRUH", "Me-HomeRealm", "Player-Self")
    e.time = 4
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_GUILD", "lol")
    e.chat("CHAT_MSG_PARTY", "bruh")
    equal(#e.sent, 2)
    e.time = 9
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 2)
    e.time = 14.999
    equal(a:ChainActive({ key = "GUILD" }, "bruh"), true)
    e.time = 15
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 3)
    e.time = 19
    e.chat("CHAT_MSG_GUILD", "bruh")
    equal(#e.sent, 3)
end)

test("manually sending a pending trigger cancels its click prompt", function()
    local e, a = setup(nil, true)
    e.chat("CHAT_MSG_SAY", "bruh")
    assert(a.pending)
    e.chat("CHAT_MSG_SAY", "bruh", "Me-HomeRealm", "Player-Self")
    equal(a.pending, nil)
    equal(a.prompt:IsShown(), false)
    equal(a:SendPending(), false)
    e.time = 4
    e.chat("CHAT_MSG_SAY", "bruh")
    equal(a.pending, nil)
    e.time = 10
    e.chat("CHAT_MSG_SAY", "bruh")
    assert(a.pending)
end)

test("outgoing whispers suppress only the same recipient and trigger", function()
    local e, a = setup()
    a:AddWord("hello there")
    e.chat("CHAT_MSG_WHISPER_INFORM", "HELLO THERE", "Alice-Elsewhere")
    e.time = 4
    e.chat("CHAT_MSG_WHISPER", "hello there", "Alice-Elsewhere")
    equal(#e.sent, 0)
    e.chat("CHAT_MSG_WHISPER", "hello there", "Bob-Elsewhere")
    equal(#e.sent, 1)
    equal(e.sent[1].target, "Bob-Elsewhere")
    e.time = 10
    e.chat("CHAT_MSG_WHISPER", "hello there", "Alice-Elsewhere")
    equal(#e.sent, 2)
end)

test("Battle.net whispers route by account ID with independent settings and chains", function()
    local e, a = setup()
    a:AddWord("Speaking of AQ")
    assert(a.frame.events.CHAT_MSG_BN_WHISPER)
    e.bn("CHAT_MSG_BN_WHISPER", "SPEAKING OF AQ", 42)
    e.bn("CHAT_MSG_BN_WHISPER", "SPEAKING OF AQ", 43)
    equal(#e.sent, 2)
    equal(e.sent[1].chatType, "BN_WHISPER")
    equal(e.sent[1].target, 42)
    equal(e.sent[1].message, "Speaking of AQ")
    e.time = 4
    e.bn("CHAT_MSG_BN_WHISPER", "Speaking of AQ", 42)
    equal(#e.sent, 2)
    a.db.chats.BN_WHISPER = false
    e.bn("CHAT_MSG_BN_WHISPER", "bruh", 44)
    equal(#e.sent, 2)
    e.chat("CHAT_MSG_WHISPER", "bruh", "Other-HomeRealm")
    equal(#e.sent, 3)
end)

test("Battle.net outgoing events track the recipient and reject secret or invalid IDs", function()
    local e = setup()
    e.bn("CHAT_MSG_BN_WHISPER_INFORM", "bruh", 42)
    e.time = 4
    e.bn("CHAT_MSG_BN_WHISPER", "bruh", 42)
    equal(#e.sent, 0)
    for _, id in ipairs({ 0, -1, 1.5, math.huge, 0 / 0, "42", e.secret }) do
        e.bn("CHAT_MSG_BN_WHISPER", "bruh", id)
    end
    e.bn("CHAT_MSG_BN_WHISPER", "bruh")
    equal(#e.sent, 0)
    e.bn("CHAT_MSG_BN_WHISPER", e.secret, 43)
    e.locked = true
    e.bn("CHAT_MSG_BN_WHISPER", "bruh", 43)
    equal(#e.sent, 0)
    e.locked = false
    e.time = 10
    e.bn("CHAT_MSG_BN_WHISPER", "bruh", 42)
    equal(#e.sent, 1)
    equal(e.sent[1].target, 42)
end)

test("Battle.net legacy API works and unavailable API never uses character whispers", function()
    local e = setup(nil, false, true)
    e.bn("CHAT_MSG_BN_WHISPER", "bruh", 42)
    equal(e.sent[1].target, 42)
    C_BattleNet, BNSendWhisper = nil, nil
    e.bn("CHAT_MSG_BN_WHISPER", "bruh", 43)
    equal(#e.sent, 1)
    e.chat("CHAT_MSG_WHISPER", "bruh", "Other-HomeRealm")
    equal(#e.sent, 2)
    equal(e.sent[2].chatType, "WHISPER")
    local unavailable, addon = setup(nil, true, false, true)
    equal(addon.frame.events.CHAT_MSG_BN_WHISPER, nil)
    equal(addon.frame.events.CHAT_MSG_BN_WHISPER_INFORM, nil)
    unavailable.bn("CHAT_MSG_BN_WHISPER", "bruh", 42)
    equal(#unavailable.sent, 0)
    unavailable.chat("CHAT_MSG_GUILD", "bruh")
    equal(#unavailable.sent, 1)
end)

test("Battle.net false results and protected sends fall back without starting a chain", function()
    for _, failure in ipairs({ "reject", "block", "fail" }) do
        local e, a = setup()
        e[failure] = true
        e.bn("CHAT_MSG_BN_WHISPER", "bruh", 42)
        equal(#e.sent, 0)
        equal(a:ChainActive({ key = "BN_WHISPER:42" }, "bruh"), false)
        e[failure] = false
        e.time = 3
        e.bn("CHAT_MSG_BN_WHISPER", "bruh", 42)
        assert(a.pending)
        equal(a:SendPending(), true)
        equal(e.sent[1].target, 42)
    end
end)

print(string.format("%d tests passed", tests))
