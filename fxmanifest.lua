fx_version 'cerulean'
game 'gta5'

description 'NPC Clear Zone - Deletes peds and NPC vehicles in a PolyZone'
version '2.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@PolyZone/client.lua',
    '@PolyZone/BoxZone.lua',
    '@PolyZone/CircleZone.lua',
    '@PolyZone/ComboZone.lua',
}

client_scripts {
    'config.lua',
    'client.lua',
    'creation.lua',
}

server_scripts {
    'server.lua',
}

dependencies {
    'qb-core',
    'ox_lib',
    'PolyZone',
}

lua54 'yes'
