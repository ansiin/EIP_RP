fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'Codex'
description 'Configurable mailbox robbery for QBCore'
version '1.0.0'

shared_scripts {
    'config.lua',
    '@qb-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua'
}

client_script 'client/main.lua'
server_script 'server/main.lua'

dependencies {
    'qb-core',
    'qb-inventory',
    'qb-minigames'
}
