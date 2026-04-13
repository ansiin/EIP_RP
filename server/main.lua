local QBCore = exports['qb-core']:GetCoreObject()

local ActiveSessions = {}
local Cooldowns = {}
local AllowedModels = {}

math.randomseed(os.time())

local function buildAllowedModels()
    AllowedModels = {}
    for _, modelName in ipairs(Config.MailboxModels) do
        AllowedModels[joaat(modelName)] = true
    end
end

local function formatTime(seconds)
    if seconds <= 0 then
        return '0s'
    end

    local minutes = math.floor(seconds / 60)
    local remainder = seconds % 60

    if minutes > 0 and remainder > 0 then
        return ('%sm %ss'):format(minutes, remainder)
    end

    if minutes > 0 then
        return ('%sm'):format(minutes)
    end

    return ('%ss'):format(remainder)
end

local function getRequiredTool(source)
    if not Config.ItemRules.enabled then
        return nil
    end

    for _, itemName in ipairs(Config.ItemRules.requiredItems) do
        if QBCore.Functions.HasItem(source, itemName, 1) then
            return itemName
        end
    end

    return nil
end

local function roundToStep(value, step)
    local scaled = value / step
    return math.floor(scaled + 0.5) * step
end

local function makeMailboxKey(mailbox)
    local step = Config.Security.keyGranularity
    return ('%s:%.2f:%.2f:%.2f'):format(
        mailbox.model,
        roundToStep(mailbox.coords.x, step),
        roundToStep(mailbox.coords.y, step),
        roundToStep(mailbox.coords.z, step)
    )
end

local function isValidMailbox(mailbox)
    if type(mailbox) ~= 'table' then return false end
    if type(mailbox.model) ~= 'number' then return false end
    if not AllowedModels[mailbox.model] then return false end
    if type(mailbox.coords) ~= 'table' then return false end

    local x, y, z = mailbox.coords.x, mailbox.coords.y, mailbox.coords.z
    if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number' then
        return false
    end

    return true
end

local function getPlayerCoords(source)
    local ped = GetPlayerPed(source)
    if ped == 0 then return nil end
    return GetEntityCoords(ped)
end

local function isNearMailbox(source, mailbox)
    local playerCoords = getPlayerCoords(source)
    if not playerCoords then return false end

    local targetCoords = vector3(mailbox.coords.x, mailbox.coords.y, mailbox.coords.z)
    return #(playerCoords - targetCoords) <= Config.Security.interactionDistance
end

local function getPoliceCount()
    if not Config.Police.enabled then
        return 0
    end

    local _, count = QBCore.Functions.GetPlayersOnDuty(Config.Police.job)
    return count
end

local function randomToken(length)
    local charset = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
    local token = {}

    for index = 1, length do
        local randomIndex = math.random(1, #charset)
        token[index] = charset:sub(randomIndex, randomIndex)
    end

    return table.concat(token)
end

local function resolveValue(value)
    if type(value) ~= 'table' then
        return value
    end

    local isRangeTable = value.min ~= nil and value.max ~= nil
    if isRangeTable then
        for key in pairs(value) do
            if key ~= 'min' and key ~= 'max' then
                isRangeTable = false
                break
            end
        end
    end

    if isRangeTable then
        if math.type(value.min) == 'integer' and math.type(value.max) == 'integer' then
            return math.random(value.min, value.max)
        end

        return value.min + (math.random() * (value.max - value.min))
    end

    local resolved = {}
    for key, nestedValue in pairs(value) do
        resolved[key] = resolveValue(nestedValue)
    end

    return resolved
end

local function pickLootEntries()
    local picked = {}

    for _, entry in ipairs(Config.LootTable) do
        if entry.item and entry.chance and math.random(1, 100) <= entry.chance then
            picked[#picked + 1] = entry
        end
    end

    if #picked == 0 and #Config.LootTable > 0 then
        picked[1] = Config.LootTable[math.random(1, #Config.LootTable)]
    end

    return picked
end

local function tryBreakTool(source, toolName, successState)
    if not Config.ItemRules.enabled or not toolName then
        return false
    end

    local chanceTable = successState and Config.ItemRules.breakChance.success or Config.ItemRules.breakChance.fail
    local chance = chanceTable[toolName] or 0
    if chance <= 0 then
        return false
    end

    if math.random(1, 100) > chance then
        return false
    end

    if exports['qb-inventory']:RemoveItem(source, toolName, 1, false, ('sr-mailbox-robbery:%s-break'):format(successState and 'success' or 'fail')) then
        TriggerClientEvent('qb-inventory:client:ItemBox', source, QBCore.Shared.Items[toolName], 'remove')
        return true
    end

    return false
end

local function giveLoot(source)
    local picked = pickLootEntries()
    local granted = {}

    for _, entry in ipairs(picked) do
        local itemName = entry.item
        local sharedItem = QBCore.Shared.Items[itemName]
        local amountData = entry.amount or {}
        local amount = math.random(amountData.min or 1, amountData.max or amountData.min or 1)

        if sharedItem and amount > 0 then
            local canAdd = exports['qb-inventory']:CanAddItem(source, itemName, amount)
            if canAdd then
                local info = resolveValue(entry.info or {})
                local added = exports['qb-inventory']:AddItem(source, itemName, amount, false, info, 'sr-mailbox-robbery:reward')
                if added then
                    TriggerClientEvent('qb-inventory:client:ItemBox', source, sharedItem, 'add', amount)
                    granted[#granted + 1] = {
                        item = itemName,
                        label = sharedItem.label,
                        amount = amount
                    }
                end
            end
        end
    end

    return granted
end

local function buildItemsText(granted)
    local parts = {}

    for _, item in ipairs(granted) do
        parts[#parts + 1] = ('%s x%s'):format(item.label, item.amount)
    end

    return table.concat(parts, ', ')
end

local function clearSession(source, token)
    local session = ActiveSessions[source]
    if not session then return end
    if token and session.token ~= token then return end
    ActiveSessions[source] = nil
end

buildAllowedModels()

QBCore.Functions.CreateCallback('sr-mailbox-robbery:server:beginRobbery', function(source, cb, mailbox)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then
        cb({ ok = false, message = Lang:t('error.invalid_session') })
        return
    end

    if not isValidMailbox(mailbox) then
        cb({ ok = false, message = Lang:t('error.invalid_target') })
        return
    end

    if ActiveSessions[source] and ActiveSessions[source].expiresAt > os.time() then
        cb({ ok = false, message = Lang:t('error.busy') })
        return
    end

    if not isNearMailbox(source, mailbox) then
        cb({ ok = false, message = Lang:t('error.too_far') })
        return
    end

    local toolName = getRequiredTool(source)
    if Config.ItemRules.enabled and not toolName then
        cb({ ok = false, message = Lang:t('error.missing_item') })
        return
    end

    if Config.Police.enabled then
        local policeCount = getPoliceCount()
        if policeCount < Config.Police.minimum then
            cb({ ok = false, message = Lang:t('error.not_enough_police', { amount = Config.Police.minimum }) })
            return
        end
    end

    local mailboxKey = makeMailboxKey(mailbox)
    local cooldownEndsAt = Cooldowns[mailboxKey]
    if cooldownEndsAt and cooldownEndsAt > os.time() then
        cb({
            ok = false,
            message = Lang:t('error.cooldown', {
                time = formatTime(cooldownEndsAt - os.time())
            })
        })
        return
    end

    ActiveSessions[source] = {
        token = randomToken(24),
        toolName = toolName,
        mailboxKey = mailboxKey,
        model = mailbox.model,
        coords = vector3(mailbox.coords.x, mailbox.coords.y, mailbox.coords.z),
        expiresAt = os.time() + Config.Security.sessionGraceSeconds
    }

    cb({
        ok = true,
        token = ActiveSessions[source].token,
        toolName = toolName
    })
end)

QBCore.Functions.CreateCallback('sr-mailbox-robbery:server:finishRobbery', function(source, cb, token, mailbox, successState)
    local Player = QBCore.Functions.GetPlayer(source)
    local session = ActiveSessions[source]

    if not Player or not session or session.token ~= token then
        cb({ ok = false, message = Lang:t('error.invalid_session') })
        return
    end

    if not isValidMailbox(mailbox) then
        clearSession(source)
        cb({ ok = false, message = Lang:t('error.invalid_target') })
        return
    end

    if session.mailboxKey ~= makeMailboxKey(mailbox) or session.model ~= mailbox.model then
        clearSession(source)
        cb({ ok = false, message = Lang:t('error.invalid_session') })
        return
    end

    if session.expiresAt < os.time() then
        clearSession(source)
        cb({ ok = false, message = Lang:t('error.invalid_session') })
        return
    end

    if not isNearMailbox(source, mailbox) then
        clearSession(source)
        cb({ ok = false, message = Lang:t('error.too_far') })
        return
    end

    if not successState then
        local brokeItem = tryBreakTool(source, session.toolName, false)
        clearSession(source)

        if brokeItem then
            cb({
                ok = false,
                message = Lang:t('error.broken_item', {
                    item = QBCore.Shared.Items[session.toolName].label
                })
            })
            return
        end

        cb({ ok = false, message = Lang:t('error.failed') })
        return
    end

    local granted = giveLoot(source)
    if #granted == 0 then
        clearSession(source)
        cb({ ok = false, message = Lang:t('error.inventory_full') })
        return
    end

    Cooldowns[session.mailboxKey] = os.time() + Config.Security.cooldownSeconds
    local brokeItem = tryBreakTool(source, session.toolName, true)
    clearSession(source)

    local itemsText = buildItemsText(granted)
    local message = Lang:t('success.mailbox_robbed')
    if brokeItem then
        message = ('%s %s'):format(message, Lang:t('error.broken_item', {
            item = QBCore.Shared.Items[session.toolName].label
        }))
    end

    cb({
        ok = true,
        message = message,
        itemsText = itemsText
    })
end)

RegisterNetEvent('sr-mailbox-robbery:server:cancelRobbery', function(token)
    clearSession(source, token)
end)

AddEventHandler('playerDropped', function()
    clearSession(source)
end)

CreateThread(function()
    buildAllowedModels()

    while true do
        Wait(5 * 60 * 1000)

        local now = os.time()
        for mailboxKey, expiresAt in pairs(Cooldowns) do
            if expiresAt <= now then
                Cooldowns[mailboxKey] = nil
            end
        end

        for src, session in pairs(ActiveSessions) do
            if session.expiresAt <= now then
                ActiveSessions[src] = nil
            end
        end
    end
end)
