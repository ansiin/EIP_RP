Config = {}

Config.Debug = false
Config.Locale = 'en'

Config.Target = {
    system = 'qb-target', -- 'qb-target' or 'ox_target'
    icon = 'fas fa-mail-bulk',
    label = 'Rob mailbox',
    distance = 1.5
}

Config.MailboxModels = {
    'prop_postbox_01a',
    'prop_postbox_ss_01a',
    'v_corp_postbox',
    'v_corp_postboxa'
}

Config.Police = {
    enabled = false,
    job = 'police',
    minimum = 0
}

Config.ItemRules = {
    enabled = true,
    requiredItems = {
        'advancedlockpick',
        'lockpick'
    },
    breakChance = {
        fail = {
            lockpick = 30,
            advancedlockpick = 15
        },
        success = {
            lockpick = 0,
            advancedlockpick = 0
        }
    }
}

Config.Progressbar = {
    duration = 8500,
    label = 'Searching the mailbox...',
    canCancel = true
}

Config.Animation = {
    dict = 'amb@prop_human_bum_bin@idle_b',
    clip = 'idle_d',
    flags = 49
}

Config.Minigame = {
    resource = 'qb-minigames',
    type = 'Skillbar', -- Skillbar, Lockpick, KeyMinigame, Hacking
    skillbar = {
        difficulty = 'medium',
        keys = '1234'
    },
    lockpick = {
        pins = 5
    },
    keyminigame = {
        amount = 10
    },
    hacking = {
        solutionSize = 4,
        timeout = 15
    }
}

Config.Security = {
    interactionDistance = 2.0,
    sessionGraceSeconds = 30,
    cooldownSeconds = 30 * 60,
    keyGranularity = 1.0
}

Config.LootTable = {
    { item = 'plastic', amount = { min = 1, max = 3 }, chance = 55 },
    { item = 'metalscrap', amount = { min = 1, max = 2 }, chance = 40 },
    { item = 'copper', amount = { min = 1, max = 2 }, chance = 28 },
    { item = 'aluminum', amount = { min = 1, max = 2 }, chance = 24 },
    { item = 'rubber', amount = { min = 1, max = 2 }, chance = 24 },
    { item = 'water_bottle', amount = { min = 1, max = 1 }, chance = 18 },
    { item = 'sandwich', amount = { min = 1, max = 1 }, chance = 12 },
    { item = 'stickynote', amount = { min = 1, max = 1 }, chance = 10, info = { label = 'Unread delivery note' } },
    { item = 'markedbills', amount = { min = 1, max = 2 }, chance = 8, info = { worth = { min = 75, max = 225 } } },
    { item = 'rolex', amount = { min = 1, max = 1 }, chance = 2 }
}
