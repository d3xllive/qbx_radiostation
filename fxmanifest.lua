fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'qbx_radiostation'
author 'd3xllive'
description 'QBox icin dinamik radyo istasyonu / yayin sistemi'
version '1.0.0'

shared_scripts {
    'config.lua'
}

client_scripts {
    'client/voice_bridge.lua',
    'client/main.lua',
    'client/vehicle_radio.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua'
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/css/style.css',
    'web/js/app.js'
}

dependencies {
    'qbx_core',
    'oxmysql'
}
