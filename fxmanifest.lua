fx_version 'cerulean'
game 'gta5'
name 'rsg-anpr'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-anpr'
description 'RSG number plate recognition for the police of FiveM for GTA V Enhanced: a plate reader in patrol cars, cameras along the roads and a watch list'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua' }
client_scripts { 'client/main.lua', 'client/reader.lua', 'client/page.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/main.lua', 'server/plates.lua', 'server/reader.lua', 'server/cameras.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'oxmysql' }
