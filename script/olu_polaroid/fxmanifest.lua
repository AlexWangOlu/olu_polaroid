fx_version 'cerulean'
game 'gta5'
author 'OULU'
description 'Instant photography, physical albums, world frames and camera shops'
version '1.0.1'

dependencies { '/onesync', 'oulu_camera_assets', 'ox_lib', 'oxmysql', 'qbx_core', 'ox_inventory', 'screenshot-basic' }
shared_scripts { '@ox_lib/init.lua', 'locale.lua', 'config.lua' }
client_scripts {
    'client/input.lua', 'client/catalog.lua', 'client/dui_manager.lua', 'client/bench.lua',
    'client/lcd.lua', 'client/observers.lua', 'client/paper.lua', 'client/live.lua',
    'client/perf.lua', 'client/frames.lua', 'client/album.lua', 'client/studio.lua'
}
server_scripts {
    '@oxmysql/lib/MySQL.lua', 'server/status.js', 'server/file.js', 'server/spatial.lua',
    'server/prints.lua', 'server/frames.lua', 'server/album.lua', 'server/studio.lua'
}
ui_page 'dui/audio.html'
files {
    'locales/*.json', 'dui/*.html', 'dui/*.css', 'dui/*.js', 'dui/*.png',
    'dui/*.woff2', 'dui/975Yuan-OFL.txt', 'dui/shaders/film.frag'
}
