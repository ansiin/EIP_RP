local QBCore = exports['qb-core']:GetCoreObject()

local isBusy = false
local targetRegistered = false
local allowedModels = {}

local function debugLog(...)
    if not Config.Debug then return end
    local parts = {}
    for index = 1, select('#', ...) do
        parts[index] = tostring(select(index, ...))
    end
    print(('[sr-mailbox-robbery] %s'):format(table.concat(parts, ' ')))
end

local function notify(message, messageType, length)
    QBCore.Functions.Notify(message, messageType or 'primary', length or 5000)
end

local function registerAllowedModels()
    allowedModels = {}
    for _, modelName in ipairs(Config.MailboxModels) do
        allowedModels[joaat(modelName)] = modelName
    end
end

local function waitForResource(resourceName, timeoutMs)
    if GetResourceState(resourceName) == 'started' then
        return true
    end

    local deadline = GetGameTimer() + (timeoutMs or 15000)
    while GetGameTimer() < deadline do
        if GetResourceState(resourceName) == 'started' then
            return true
        end
        Wait(250)
    end

    return GetResourceState(resourceName) == 'started'
end

local function hasRequiredItem()
    if not Config.ItemRules.enabled then
        return true
    end

    for _, itemName in ipairs(Config.ItemRules.requiredItems) do
        if QBCore.Functions.HasItem(itemName, 1) then
            return true
        end
    end

    return false
end

local function canRobMailbox(entity)
    if isBusy then return false end
    if not DoesEntityExist(entity) then return false end
    if IsPedInAnyVehicle(PlayerPedId(), false) then return false end
    if not allowedModels[GetEntityModel(entity)] then return false end
    if not hasRequiredItem() then return false end
    return true
end

local function getMailboxData(entity)
    if not DoesEntityExist(entity) then return nil end

    local model = GetEntityModel(entity)
    local modelName = allowedModels[model]
    if not modelName then return nil end

    local coords = GetEntityCoords(entity)
    return {
        model = model,
        modelName = modelName,
        coords = {
            x = coords.x,
            y = coords.y,
            z = coords.z
        }
    }
end

local function playConfiguredMinigame()
    if not waitForResource(Config.Minigame.resource, 5000) then
        return false, Lang:t('error.missing_minigame')
    end

    if Config.Minigame.resource ~= 'qb-minigames' then
        return false, Lang:t('error.unsupported_minigame')
    end

    if Config.Minigame.type == 'Skillbar' then
        return exports['qb-minigames']:Skillbar(
            Config.Minigame.skillbar.difficulty,
            Config.Minigame.skillbar.keys
        )
    end

    if Config.Minigame.type == 'Lockpick' then
        return exports['qb-minigames']:Lockpick(Config.Minigame.lockpick.pins)
    end

    if Config.Minigame.type == 'KeyMinigame' then
        local result = exports['qb-minigames']:KeyMinigame(Config.Minigame.keyminigame.amount)
        return result and not result.quit
    end

    if Config.Minigame.type == 'Hacking' then
        return exports['qb-minigames']:Hacking(
            Config.Minigame.hacking.solutionSize,
            Config.Minigame.hacking.timeout
        )
    end

    return false, Lang:t('error.unsupported_minigame')
end

local function handleFinishResponse(response, robberySucceeded)
    if not response then
        notify(Lang:t('error.invalid_session'), 'error')
        return
    end

    if response.message then
        notify(response.message, response.ok and 'success' or 'error')
    elseif robberySucceeded and not response.ok then
        notify(Lang:t('error.invalid_session'), 'error')
    end

    if response.ok and response.itemsText then
        notify(Lang:t('success.found_items', { items = response.itemsText }), 'success', 6500)
    end
end

local function cancelRobbery(token)
    if token then
        TriggerServerEvent('sr-mailbox-robbery:server:cancelRobbery', token)
    end
    isBusy = false
    ClearPedTasks(PlayerPedId())
end

local function attemptMailboxRobbery(entity)
    if isBusy then
        notify(Lang:t('error.busy'), 'error')
        return
    end

    local mailbox = getMailboxData(entity)
    if not mailbox then
        notify(Lang:t('error.invalid_target'), 'error')
        return
    end

    if IsPedInAnyVehicle(PlayerPedId(), false) then
        notify(Lang:t('error.cannot_do_that'), 'error')
        return
    end

    if not hasRequiredItem() then
        notify(Lang:t('error.missing_item'), 'error')
        return
    end

    local beginResponse = QBCore.Functions.TriggerCallback('sr-mailbox-robbery:server:beginRobbery', mailbox)
    if not beginResponse or not beginResponse.ok then
        notify(beginResponse and beginResponse.message or Lang:t('error.invalid_session'), 'error')
        return
    end

    isBusy = true
    local token = beginResponse.token

    local minigameSuccess, minigameMessage = playConfiguredMinigame()
    if minigameMessage then
        cancelRobbery(token)
        notify(minigameMessage, 'error')
        return
    end

    if not minigameSuccess then
        local finishResponse = QBCore.Functions.TriggerCallback('sr-mailbox-robbery:server:finishRobbery', token, mailbox, false)
        isBusy = false
        ClearPedTasks(PlayerPedId())
        handleFinishResponse(finishResponse, false)
        return
    end

    QBCore.Functions.Progressbar('sr_mailbox_robbery', Config.Progressbar.label or Lang:t('progress.rummaging'), Config.Progressbar.duration, false, Config.Progressbar.canCancel, {
        disableMovement = true,
        disableCarMovement = true,
        disableMouse = false,
        disableCombat = true
    }, {
        animDict = Config.Animation.dict,
        anim = Config.Animation.clip,
        flags = Config.Animation.flags
    }, {}, {}, function()
        local finishResponse = QBCore.Functions.TriggerCallback('sr-mailbox-robbery:server:finishRobbery', token, mailbox, true)
        isBusy = false
        ClearPedTasks(PlayerPedId())
        handleFinishResponse(finishResponse, true)
    end, function()
        notify(Lang:t('error.cancelled'), 'error')
        cancelRobbery(token)
    end)
end

local function registerQbTarget()
    exports['qb-target']:AddTargetModel(Config.MailboxModels, {
        options = {
            {
                icon = Config.Target.icon,
                label = Config.Target.label,
                action = function(entity)
                    attemptMailboxRobbery(entity)
                end,
                canInteract = function(entity)
                    return canRobMailbox(entity)
                end
            }
        },
        distance = Config.Target.distance
    })
end

local function registerOxTarget()
    exports.ox_target:addModel(Config.MailboxModels, {
        {
            name = 'sr_mailbox_robbery',
            icon = Config.Target.icon,
            label = Config.Target.label,
            distance = Config.Target.distance,
            canInteract = function(entity)
                return canRobMailbox(entity)
            end,
            onSelect = function(data)
                attemptMailboxRobbery(data.entity)
            end
        }
    })
end

local function removeTargets()
    if not targetRegistered then return end

    if Config.Target.system == 'qb-target' and GetResourceState('qb-target') == 'started' then
        exports['qb-target']:RemoveTargetModel(Config.MailboxModels, Config.Target.label)
    elseif Config.Target.system == 'ox_target' and GetResourceState('ox_target') == 'started' then
        exports.ox_target:removeModel(Config.MailboxModels, 'sr_mailbox_robbery')
    end

    targetRegistered = false
end

local function registerTargets()
    if targetRegistered then return end

    registerAllowedModels()

    if Config.Target.system == 'qb-target' then
        if not waitForResource('qb-target', 15000) then
            notify(Lang:t('error.missing_target_resource'), 'error')
            return
        end

        registerQbTarget()
        targetRegistered = true
        return
    end

    if Config.Target.system == 'ox_target' then
        if not waitForResource('ox_target', 15000) then
            notify(Lang:t('error.missing_target_resource'), 'error')
            return
        end

        registerOxTarget()
        targetRegistered = true
        return
    end

    notify(Lang:t('error.unsupported_target'), 'error')
end

RegisterNetEvent('QBCore:Client:UpdateObject', function()
    QBCore = exports['qb-core']:GetCoreObject()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    removeTargets()
end)

CreateThread(function()
    registerAllowedModels()
    Wait(1000)
    registerTargets()
    debugLog('Registered target system:', Config.Target.system)
end)
