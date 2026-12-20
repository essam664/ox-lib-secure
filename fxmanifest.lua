fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'ox_lib_secure'
author 'essam664'
version '2.1.0'
description 'Security, permissions, Arabic notifications and ox_lib-compatible UI library (SecureLib) for FiveM; runs alone or next to official ox_lib'
repository 'https://github.com/essam664/ox-lib-secure'

shared_scripts { 'config/client.lua' }

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/main.lua',
    'server/core/state.lua',
    'server/core/utils.lua',
    'server/core/security.lua',
    'server/core/validator.lua',
    'server/core/rate_limiter.lua',
    'server/core/localization.lua',
    'server/core/logger.lua',
    'server/core/database.lua',
    'server/database/queries.lua',
    'server/database/migrations.lua',
    'server/core/permissions.lua',
    'server/modules/discord.lua',
    'server/core/players.lua',
    'server/core/sessions.lua',
    'server/core/systems.lua',
    'server/core/keywords.lua',
    'server/core/queue.lua',
    'server/core/notifications.lua',
    'server/core/errors.lua',
    'server/core/logs.lua',
    'server/modules/audit.lua',
    'server/modules/storage.lua',
    'server/modules/error_handler.lua',
    'server/core/events.lua',
    'server/commands/admin.lua',
    'server/core/exports.lua',
    'server/main.lua'
}

client_scripts {
    'client/core/ui.lua',
    'client/lib/ui.lua',
    'client/core/notifications.lua',
    'client/core/events.lua',
    'client/main.lua'
}

ui_page 'html/index.html'
files { 'html/index.html', 'html/css/style.css', 'html/js/app.js', 'html/js/sounds.js', 'import.lua' }
dependencies { 'oxmysql' }
