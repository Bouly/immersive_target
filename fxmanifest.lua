fx_version 'cerulean'
game 'gta5'

author 'Immersive RP'
description 'Immersive Target - Systeme de ciblage avec IK main realiste'
version '1.0.0'

lua54 'yes'

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/js/*.js',
    'web/fonts/*.ttf',
    'web/fonts/*.woff',
    'web/fonts/*.woff2',
    'configs/*.json'
}

shared_scripts {
    '@ox_lib/init.lua',
    'shared/config.lua'
}

client_scripts {
    'client/state.lua',
    'client/utils.lua',
    'client/zones.lua',
    'client/entities.lua',
    'client/ik.lua',
    'client/defaults.lua',
    'client/targeting.lua',
    'client/nui.lua',
    'client/api.lua',
    'client/main.lua',
    'client/debug.lua',
    'client/compat/ox_target.lua'
}

-- Convars (ox_target compatible)
convar_category 'Immersive Target' {
    'Configuration',
    {
        {'Enable debug mode', 'immersive_target:debug', 'CV_BOOL', 'false'},
        {'Maximum interaction distance', 'immersive_target:maxDistance', 'CV_FLOAT', '1.0'},
        {'Use NUI menu instead of 3D', 'immersive_target:useNui', 'CV_BOOL', 'false'},
    }
}

server_scripts {
    'server/main.lua'
}

provides {
    'ox_target',
    'qtarget'
}
