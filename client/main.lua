local QBX = exports.qbx_core

local isDjPanelOpen = false
local isDuckingActive = false
local isLiveGuest = false

-- ==================== DJ PANELİ AÇMA KOMUTU ====================
RegisterCommand(Config.Commands.djPanel or 'djpanel', function()
    TriggerServerEvent('radiostation:server:requestDjPanel')
end, false)

-- ==================== ISTASYON KURMA ====================
RegisterCommand(Config.Commands.createStation, function(source, args)
    local name = args[1]
    local frequency = tonumber(args[2])

    if not name or not frequency then
        exports.qbx_core:Notify('Kullanim: /' .. Config.Commands.createStation .. ' [isim] [frekans]', 'error')
        return
    end

    if frequency < Config.MinFrequency or frequency > Config.MaxFrequency then
        exports.qbx_core:Notify(('Frekans %s ile %s arasinda olmali'):format(Config.MinFrequency, Config.MaxFrequency), 'error')
        return
    end

    TriggerServerEvent('radiostation:server:createStation', name, frequency)
end, false)

-- ==================== FREKANSA GECIS (DINLEME) ====================
RegisterCommand(Config.Commands.tuneStation, function(source, args)
    local frequency = tonumber(args[1])
    if not frequency then
        exports.qbx_core:Notify('Kullanim: /' .. Config.Commands.tuneStation .. ' [frekans]', 'error')
        return
    end

    if Config.VehicleOnlyListening then
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle == 0 then
            exports.qbx_core:Notify('Radyo yayınını sadece bir aracın içindeyken dinleyebilirsin!', 'error')
            return
        end
    end

    RadioBridge.TuneToFrequency(frequency)
    TriggerServerEvent('radiostation:server:registerListener', frequency)
    exports.qbx_core:Notify(('%s frekansina baglandin (Araç Radyosu)'):format(frequency), 'success')
end, false)

-- ==================== DINLEMEYI BIRAKMA ====================
RegisterCommand(Config.Commands.stopListening, function()
    RadioBridge.LeaveFrequency()
    TriggerServerEvent('radiostation:server:unregisterListener')
    exports.qbx_core:Notify('Radyo baglantin kesildi', 'primary')
end, false)

-- ==================== 1. İSTEK PARÇA KOMUTU (/istek) ====================
RegisterCommand(Config.Commands.requestSong or 'istek', function(source, args)
    if #args == 0 then
        exports.qbx_core:Notify('Kullanım: /istek [YouTube Linki/Şarkı] [Mesajınız]', 'error')
        return
    end

    local url = args[1]
    local messageTable = {}
    for i = 2, #args do
        table.insert(messageTable, args[i])
    end
    local message = table.concat(messageTable, ' ')
    if message == '' then message = 'Dinleyici İstek Parçası' end

    TriggerServerEvent('radiostation:server:submitSongRequest', url, message)
end, false)

-- ==================== YAYIN AC/KAPA (sahip/host) ====================
RegisterCommand(Config.Commands.toggleBroadcast, function()
    local frequency = RadioBridge.GetCurrentFrequency()
    if not frequency then
        exports.qbx_core:Notify('Once bir frekansa baglanmalisin', 'error')
        return
    end

    TriggerServerEvent('radiostation:server:requestBroadcastToggle', frequency)
end, false)

-- ==================== CO-HOST YONETIMI (sadece istasyon sahibi) ====================
RegisterCommand(Config.Commands.addHost, function(source, args)
    local targetId = tonumber(args[1])
    if not targetId then
        exports.qbx_core:Notify('Kullanim: /' .. Config.Commands.addHost .. ' [oyuncu id]', 'error')
        return
    end
    TriggerServerEvent('radiostation:server:addHost', targetId)
end, false)

RegisterCommand(Config.Commands.removeHost, function(source, args)
    local targetId = tonumber(args[1])
    if not targetId then
        exports.qbx_core:Notify('Kullanim: /' .. Config.Commands.removeHost .. ' [oyuncu id]', 'error')
        return
    end
    TriggerServerEvent('radiostation:server:removeHost', targetId)
end, false)

RegisterCommand(Config.Commands.listHosts, function()
    TriggerServerEvent('radiostation:server:requestHostList')
end, false)

RegisterNetEvent('radiostation:client:receiveHostList', function(stationName, hosts)
    if #hosts == 0 then
        exports.qbx_core:Notify(('%s icin kayitli co-host yok'):format(stationName), 'primary')
        return
    end

    print(('[Radyo] %s co-host listesi:'):format(stationName))
    for _, host in ipairs(hosts) do
        print(('- %s'):format(host.citizenid))
    end
    exports.qbx_core:Notify('Co-host listesi konsola yazildi (F8)', 'primary')
end)

RegisterNetEvent('radiostation:client:setBroadcastState', function(state, frequency)
    RadioBridge.SetBroadcasting(state, frequency)
    if state then
        exports.qbx_core:Notify('Yayina basladin, canli stüdyo devrede', 'success')
    else
        exports.qbx_core:Notify('Yayini durdurdun', 'primary')
    end
end)

RegisterNetEvent('radiostation:client:broadcastDenied', function()
    exports.qbx_core:Notify('Bu istasyonda yayin yapma yetkin yok', 'error')
end)

-- ==================== 2. CANLI KONUK / CALLER NET EVENT ====================
RegisterNetEvent('radiostation:client:setAsLiveGuest', function(state, frequency, stationName)
    isLiveGuest = state
    if state then
        RadioBridge.SetLiveGuestMode(true, frequency)
        exports.qbx_core:Notify(('%s CANLI YAYINA bağlandın! Mikrofonun açık.'):format(stationName or 'Radyo'), 'success')
    else
        RadioBridge.SetLiveGuestMode(false)
        exports.qbx_core:Notify('Canlı yayın bağlantın sonlandırıldı.', 'primary')
    end
end)

-- ==================== ISTASYON LISTESI ====================
RegisterCommand(Config.Commands.stationList, function()
    TriggerServerEvent('radiostation:server:requestStationList')
end, false)

RegisterNetEvent('radiostation:client:receiveStationList', function(stations)
    if #stations == 0 then
        exports.qbx_core:Notify('Aktif istasyon yok', 'primary')
        return
    end

    for _, station in ipairs(stations) do
        local status = station.is_live and '~g~YAYINDA' or '~r~KAPALI'
        print(('[Radyo] %s - %s MHz - %s'):format(station.name, station.frequency, status))
    end
    exports.qbx_core:Notify('Istasyon listesi konsola yazildi (F8)', 'primary')
end)

-- ==================== NUI / DJ PANEL NET EVENTS ====================
RegisterNetEvent('radiostation:client:openDjPanel', function(panelData)
    isDjPanelOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'openPanel',
        data = panelData
    })
end)

RegisterNetEvent('radiostation:client:syncAudio', function(url, title, offset, volume)
    if not isDjPanelOpen and not RadioBridge.IsBroadcasting() and not isLiveGuest then
        if Config.VehicleOnlyListening then
            local ped = PlayerPedId()
            local vehicle = GetVehiclePedIsIn(ped, false)
            if vehicle == 0 then
                return
            end
        end
    end

    SendNUIMessage({
        action = 'syncAudio',
        url = url,
        title = title,
        offset = offset,
        volume = volume
    })
end)

RegisterNetEvent('radiostation:client:stopAudio', function()
    SendNUIMessage({
        action = 'stopAudio'
    })
end)

RegisterNetEvent('radiostation:client:setVolume', function(volume)
    SendNUIMessage({
        action = 'setVolume',
        volume = volume
    })
end)

RegisterNetEvent('radiostation:client:playSfx', function(sfx)
    if not isDjPanelOpen and not RadioBridge.IsBroadcasting() and not isLiveGuest then
        if Config.VehicleOnlyListening then
            local ped = PlayerPedId()
            local vehicle = GetVehiclePedIsIn(ped, false)
            if vehicle == 0 then
                return
            end
        end
    end

    SendNUIMessage({
        action = 'playSfx',
        sfx = sfx
    })
end)

RegisterNetEvent('radiostation:client:updateListeners', function(count)
    SendNUIMessage({
        action = 'updateListeners',
        count = count
    })
end)

RegisterNetEvent('radiostation:client:updateTrackInfo', function(data)
    SendNUIMessage({
        action = 'updateTrackInfo',
        data = data
    })
end)

RegisterNetEvent('radiostation:client:updateQueue', function(queue)
    SendNUIMessage({
        action = 'updateQueue',
        queue = queue
    })
end)

RegisterNetEvent('radiostation:client:updateRequests', function(requests)
    SendNUIMessage({
        action = 'updateRequests',
        requests = requests
    })
end)

RegisterNetEvent('radiostation:client:updateGuest', function(guest)
    SendNUIMessage({
        action = 'updateGuest',
        guest = guest
    })
end)

RegisterNetEvent('radiostation:client:updatePlaylists', function(playlists)
    SendNUIMessage({
        action = 'updatePlaylists',
        playlists = playlists
    })
end)

RegisterNetEvent('radiostation:client:updateStationLogo', function(data)
    SendNUIMessage({
        action = 'updateStationLogo',
        data = data
    })
end)

RegisterNetEvent('radiostation:client:updateHosts', function(hosts)
    SendNUIMessage({
        action = 'updateHosts',
        hosts = hosts
    })
end)

RegisterNetEvent('radiostation:client:updateStationState', function(data)
    SendNUIMessage({
        action = 'updateStationInfo',
        data = data
    })
end)

-- ==================== NUI CALLBACKS ====================
RegisterNUICallback('closePanel', function(data, cb)
    isDjPanelOpen = false
    SetNuiFocus(false, false)
    cb('ok')
end)

RegisterNUICallback('playTrackNow', function(data, cb)
    TriggerServerEvent('radiostation:server:playTrackNow', data)
    cb('ok')
end)

RegisterNUICallback('stopTrack', function(data, cb)
    TriggerServerEvent('radiostation:server:stopTrack', data)
    cb('ok')
end)

RegisterNUICallback('addTrackToQueue', function(data, cb)
    TriggerServerEvent('radiostation:server:addTrackToQueue', data)
    cb('ok')
end)

RegisterNUICallback('removeQueueTrack', function(data, cb)
    TriggerServerEvent('radiostation:server:removeQueueTrack', data)
    cb('ok')
end)

RegisterNUICallback('clearQueue', function(data, cb)
    TriggerServerEvent('radiostation:server:clearQueue', data)
    cb('ok')
end)

RegisterNUICallback('skipTrack', function(data, cb)
    TriggerServerEvent('radiostation:server:skipTrack', data)
    cb('ok')
end)

RegisterNUICallback('setStationVolume', function(data, cb)
    TriggerServerEvent('radiostation:server:setStationVolume', data)
    cb('ok')
end)

RegisterNUICallback('triggerSfx', function(data, cb)
    TriggerServerEvent('radiostation:server:triggerSfx', data)
    cb('ok')
end)

RegisterNUICallback('toggleBroadcast', function(data, cb)
    TriggerServerEvent('radiostation:server:requestBroadcastToggle', data.frequency)
    cb('ok')
end)

RegisterNUICallback('addHost', function(data, cb)
    TriggerServerEvent('radiostation:server:addHost', data.targetId)
    cb('ok')
end)

RegisterNUICallback('removeHost', function(data, cb)
    TriggerServerEvent('radiostation:server:removeHost', data.targetId)
    cb('ok')
end)

RegisterNUICallback('setStudioMic', function(data, cb)
    RadioBridge.SetStudioMic(data.active == true)
    cb('ok')
end)

RegisterNUICallback('trackFinished', function(data, cb)
    TriggerServerEvent('radiostation:server:skipTrack', data)
    cb('ok')
end)

-- İstek Parça NUI Callback'leri
RegisterNUICallback('acceptSongRequest', function(data, cb)
    TriggerServerEvent('radiostation:server:acceptSongRequest', data)
    cb('ok')
end)

RegisterNUICallback('rejectSongRequest', function(data, cb)
    TriggerServerEvent('radiostation:server:rejectSongRequest', data)
    cb('ok')
end)

RegisterNUICallback('clearSongRequests', function(data, cb)
    TriggerServerEvent('radiostation:server:clearSongRequests', data)
    cb('ok')
end)

-- Canlı Konuk NUI Callback'leri
RegisterNUICallback('connectLiveGuest', function(data, cb)
    TriggerServerEvent('radiostation:server:connectLiveGuest', data)
    cb('ok')
end)

RegisterNUICallback('disconnectLiveGuest', function(data, cb)
    TriggerServerEvent('radiostation:server:disconnectLiveGuest', data)
    cb('ok')
end)

-- Çalma Listesi NUI Callback'leri
RegisterNUICallback('createPlaylist', function(data, cb)
    TriggerServerEvent('radiostation:server:createPlaylist', data)
    cb('ok')
end)

RegisterNUICallback('addTrackToPlaylist', function(data, cb)
    TriggerServerEvent('radiostation:server:addTrackToPlaylist', data)
    cb('ok')
end)

RegisterNUICallback('removeTrackFromPlaylist', function(data, cb)
    TriggerServerEvent('radiostation:server:removeTrackFromPlaylist', data)
    cb('ok')
end)

RegisterNUICallback('deletePlaylist', function(data, cb)
    TriggerServerEvent('radiostation:server:deletePlaylist', data)
    cb('ok')
end)

RegisterNUICallback('loadPlaylistToQueue', function(data, cb)
    TriggerServerEvent('radiostation:server:loadPlaylistToQueue', data)
    cb('ok')
end)

RegisterNetEvent('radiostation:client:updateAds', function(ads)
    SendNUIMessage({
        action = 'updateAds',
        ads = ads
    })
end)

RegisterNetEvent('radiostation:client:showSongHud', function(data)
    SendNUIMessage({
        action = 'showSongHud',
        station = data.station,
        title = data.title
    })
end)

-- Reklam & Logo NUI Callback'leri
RegisterNUICallback('createRadioAd', function(data, cb)
    TriggerServerEvent('radiostation:server:createRadioAd', data)
    cb('ok')
end)

RegisterNUICallback('playRadioAd', function(data, cb)
    TriggerServerEvent('radiostation:server:playRadioAd', data)
    cb('ok')
end)

RegisterNUICallback('updateStationLogo', function(data, cb)
    TriggerServerEvent('radiostation:server:updateStationLogo', data)
    cb('ok')
end)

-- ==================== DJ MİKROFONU DUCKING THREAD ====================
if Config.EnableDucking then
    CreateThread(function()
        while true do
            Wait(250)
            if RadioBridge.IsBroadcasting() then
                local isTalking = NetworkIsPlayerTalking(PlayerId()) or (MumbleIsPlayerTalking and MumbleIsPlayerTalking(PlayerId()))
                if isTalking and not isDuckingActive then
                    isDuckingActive = true
                    SendNUIMessage({ action = 'setDucking', ducked = true })
                elseif not isTalking and isDuckingActive then
                    isDuckingActive = false
                    SendNUIMessage({ action = 'setDucking', ducked = false })
                end
            elseif isDuckingActive then
                isDuckingActive = false
                SendNUIMessage({ action = 'setDucking', ducked = false })
            end
        end
    end)
end

-- ==================== RESOURCE STOP ====================
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        RadioBridge.LeaveFrequency()
        TriggerServerEvent('radiostation:server:unregisterListener')
        SendNUIMessage({ action = 'stopAudio' })
        if isDjPanelOpen then
            SetNuiFocus(false, false)
        end
    end
end)
