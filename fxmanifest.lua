fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'bs_garage'
author 'Brevix Scripts'
description 'BS Garage System'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/locale.lua'
}

client_scripts {
    'client/utils.lua',
    'client/main.lua',
    'client/interaction.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/bridge.lua',
    'server/database.lua',
    'server/inventory.lua',
    'server/main.lua'
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/script.js',
    'html/img/*.png',
    'html/images/*.*'
}

dependencies {
    'oxmysql',
    'ox_lib'
}
