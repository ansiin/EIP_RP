local Translations = {
    error = {
        busy = 'You are already robbing a mailbox.',
        invalid_target = 'This mailbox cannot be robbed.',
        cannot_do_that = 'You cannot rob a mailbox right now.',
        missing_item = 'You need a lockpick to rob this mailbox.',
        missing_target_resource = 'The configured target resource is not started.',
        missing_minigame = 'The configured minigame resource is not started.',
        unsupported_target = 'Unsupported target system in config.',
        unsupported_minigame = 'Unsupported minigame type in config.',
        too_far = 'You moved too far away from the mailbox.',
        cooldown = 'This mailbox is empty. Try again in %{time}.',
        not_enough_police = 'Not enough police on duty (%{amount} required).',
        failed = 'You failed to crack the mailbox.',
        broken_item = 'Your %{item} broke.',
        inventory_full = 'You do not have enough space for the loot.',
        invalid_session = 'The robbery session expired. Try again.',
        cancelled = 'Mailbox robbery cancelled.'
    },
    success = {
        mailbox_robbed = 'You stole something from the mailbox.',
        found_items = 'You found: %{items}'
    },
    progress = {
        rummaging = 'Searching the mailbox...'
    }
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})
