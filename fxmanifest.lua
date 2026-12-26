fx_version 'cerulean'
game 'gta5'
name 'rsg-armouredvan'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-armouredvan'
description 'RSG armoured van job for FiveM for GTA V Enhanced: bring valuables to their owners for Gruppe Sechs or Bobcat Security, undamaged and past the robbers'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/locations.lua' }
client_scripts { 'client/main.lua', 'client/ambush.lua' }
server_scripts { '@rsg-core/shared/economy.lua', '@rsg-core/shared/employment.lua', 'server/main.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core' }
