fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'ChatGPT'
description 'RealRPG-style custom NUI chat/payment/admin/inventory notifications for ESX Legacy'
version '1.3.0'

shared_script 'config.lua'
client_script 'client.lua'
server_script 'server.lua'

client_exports {
    'ReportVehicleLockState',
    'SendVehicleLockState'
}

server_exports {
    'SendVehicleLockByPlate',
    'ReportVehicleLockState'
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/assets/*.svg'
}

dependency 'es_extended'
