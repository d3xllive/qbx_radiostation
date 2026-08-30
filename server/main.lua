local QBX = exports.qbx_core

local function Notify(src, msg, msgType)
    if exports.qbx_core and exports.qbx_core.Notify then
        exports.qbx_core:Notify(src, msg, msgType or 'primary')
    else
        TriggerClientEvent('QBCore:Notify', src, msg, msgType or 'primary')
    end
end

local activeBroadcasters = {}      -- [frequency] = source
local stationListeners = {}        -- [frequency] = { [source] = true }
local playerActiveFrequency = {}   -- [source] = frequency

-- Müzik senkronizasyonu
local playbackState = {}

-- İstek Parçalar: [freqStr] = { { id, senderId, senderName, url, title, note, time }, ... }
local stationRequests = {}

-- Canlı Konuk / Caller: [freqStr] = targetSrc
local stationGuests = {}

local function GetOrCreatePlaybackState(frequency)
    local freqStr = tostring(frequency)
    if not playbackState[freqStr] then
        playbackState[freqStr] = {
            isPlaying = false,
            url = nil,
            title = 'Henüz Parça Seçilmedi',
            duration = 0,
            startedAt = 0,
            offset = 0,
            volume = Config.DefaultMusicVolume or 80,
            queue = {}
        }
    end
    return playbackState[freqStr]
end

local function GetListenerCount(frequency)
    local freqStr = tostring(frequency)
    if not stationListeners[freqStr] then return 0 end
    local count = 0
    for src, _ in pairs(stationListeners[freqStr]) do
        if GetPlayerPing(src) > 0 then
            count = count + 1
        else
            stationListeners[freqStr][src] = nil
        end
    end
    return count
end

local function BroadcastToFrequencyListeners(frequency, eventName, ...)
    local freqStr = tostring(frequency)
    local sent = {}

    -- 1. Tüm dinleyicilere gönder
    if stationListeners[freqStr] then
        for src, _ in pairs(stationListeners[freqStr]) do
            if GetPlayerPing(src) > 0 then
                TriggerClientEvent(eventName, src, ...)
                sent[src] = true
            else
                stationListeners[freqStr][src] = nil
            end
        end
    end

    -- 2. Aktif yayıncıya (DJ) gönder
    local broadcasterSrc = activeBroadcasters[freqStr]
    if broadcasterSrc and GetPlayerPing(broadcasterSrc) > 0 and not sent[broadcasterSrc] then
        TriggerClientEvent(eventName, broadcasterSrc, ...)
        sent[broadcasterSrc] = true
    end

    -- 3. Canlı konuğa gönder
    local guestSrc = stationGuests[freqStr]
    if guestSrc and GetPlayerPing(guestSrc) > 0 and not sent[guestSrc] then
        TriggerClientEvent(eventName, guestSrc, ...)
        sent[guestSrc] = true
    end
end

-- Bir oyuncunun sahibi ya da co-host'u olduğu istasyonu bulma
local function GetPlayerAccessibleStation(citizenid)
    local owned = MySQL.single.await('SELECT * FROM radio_stations WHERE owner_citizenid = ?', { citizenid })
    if owned then return owned, true end

    if Config.AllowCoHosts then
        local hostRow = MySQL.single.await('SELECT station_id FROM radio_hosts WHERE citizenid = ?', { citizenid })
        if hostRow then
            local hostStation = MySQL.single.await('SELECT * FROM radio_stations WHERE id = ?', { hostRow.station_id })
            if hostStation then return hostStation, false end
        end
    end
    return nil, false
end

-- ==================== ISTASYON KURMA ====================
RegisterNetEvent('radiostation:server:createStation', function(name, frequency)
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    if #name > Config.MaxStationNameLength then
        Notify(src, 'Istasyon ismi cok uzun', 'error')
        return
    end

    if Config.RequireItemToCreate then
        local item = player.Functions.GetItemByName(Config.RequiredItem)
        if not item then
            Notify(src, 'Bunun icin bir vericiye ihtiyacin var', 'error')
            return
        end
    end

    local citizenid = player.PlayerData.citizenid
    local existing = MySQL.scalar.await('SELECT COUNT(*) FROM radio_stations WHERE owner_citizenid = ?', { citizenid })
    if existing and existing >= Config.MaxStationsPerPlayer then
        Notify(src, 'Zaten bir istasyonun var', 'error')
        return
    end

    local freqExists = MySQL.scalar.await('SELECT id FROM radio_stations WHERE frequency = ?', { frequency })
    if freqExists then
        Notify(src, 'Bu frekans zaten kullanimda', 'error')
        return
    end

    MySQL.insert.await('INSERT INTO radio_stations (frequency, name, owner_citizenid) VALUES (?, ?, ?)', {
        frequency, name, citizenid
    })

    if Config.RequireItemToCreate then
        player.Functions.RemoveItem(Config.RequiredItem, 1)
    end

    Notify(src, ('%s istasyonu %s MHz frekansinda kuruldu'):format(name, frequency), 'success')
end)

-- ==================== DJ PANELİ AÇMA İSTEĞİ ====================
RegisterNetEvent('radiostation:server:requestDjPanel', function()
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    local citizenid = player.PlayerData.citizenid
    local station, isOwner = GetPlayerAccessibleStation(citizenid)

    if not station then
        Notify(src, 'Yönetebileceğin aktif bir radyo istasyonun yok', 'error')
        return
    end

    local freqStr = tostring(station.frequency)
    local state = GetOrCreatePlaybackState(freqStr)
    local count = GetListenerCount(freqStr)
    local isLive = (activeBroadcasters[freqStr] ~= nil)

    local ownerName = 'İstasyon Sahibi'
    local ownerPlayer = QBX:GetPlayerByCitizenId(station.owner_citizenid)
    if ownerPlayer and ownerPlayer.PlayerData and ownerPlayer.PlayerData.charinfo then
        ownerName = ownerPlayer.PlayerData.charinfo.firstname .. ' ' .. ownerPlayer.PlayerData.charinfo.lastname
    end

    local hosts = MySQL.query.await('SELECT citizenid FROM radio_hosts WHERE station_id = ?', { station.id }) or {}
    local formattedHosts = {}
    for _, h in ipairs(hosts) do
        local hp = QBX:GetPlayerByCitizenId(h.citizenid)
        local hName = h.citizenid
        if hp and hp.PlayerData and hp.PlayerData.charinfo then
            hName = hp.PlayerData.charinfo.firstname .. ' ' .. hp.PlayerData.charinfo.lastname
        end
        table.insert(formattedHosts, { citizenid = h.citizenid, name = hName })
    end

    -- Şarkı ofseti hesapla
    local currentOffset = state.offset
    if state.isPlaying and state.startedAt > 0 then
        currentOffset = currentOffset + (os.time() - state.startedAt)
    end

    -- Çalma Listeleri
    local playlists = MySQL.query.await('SELECT id, name, tracks FROM radio_playlists WHERE station_id = ?', { station.id }) or {}
    local formattedPlaylists = {}
    for _, pl in ipairs(playlists) do
        local decodedTracks = json.decode(pl.tracks or '[]') or {}
        table.insert(formattedPlaylists, {
            id = pl.id,
            name = pl.name,
            tracks = decodedTracks,
            count = #decodedTracks
        })
    end

    -- Reklam Kuşağı
    local ads = MySQL.query.await('SELECT id, name, audio_url, sponsor, tagline FROM radio_ads WHERE station_id IS NULL OR station_id = ?', { station.id }) or {}

    -- Canlı Konuk Bilgisi
    local guestInfo = nil
    local guestSrc = stationGuests[freqStr]
    if guestSrc and GetPlayerPing(guestSrc) > 0 then
        local gp = QBX:GetPlayer(guestSrc)
        local gName = 'Oyuncu #' .. guestSrc
        if gp and gp.PlayerData and gp.PlayerData.charinfo then
            gName = gp.PlayerData.charinfo.firstname .. ' ' .. gp.PlayerData.charinfo.lastname
        end
        guestInfo = { id = guestSrc, name = gName }
    else
        stationGuests[freqStr] = nil
    end

    local panelData = {
        station = {
            id = station.id,
            name = station.name,
            frequency = station.frequency,
            owner = ownerName,
            isLive = isLive,
            logo = station.logo_url or ''
        },
        currentTrack = {
            url = state.url,
            title = state.title,
            duration = state.duration,
            offset = currentOffset,
            isPlaying = state.isPlaying
        },
        queue = state.queue,
        requests = stationRequests[freqStr] or {},
        playlists = formattedPlaylists,
        ads = ads,
        guest = guestInfo,
        hosts = formattedHosts,
        listeners = count,
        volume = state.volume,
        isOwner = isOwner
    }

    TriggerClientEvent('radiostation:client:openDjPanel', src, panelData)
end)

-- ==================== DİNLİYİCİ KAYIT / AYRILMA ====================
RegisterNetEvent('radiostation:server:registerListener', function(frequency)
    local src = source
    local freqStr = tostring(frequency)

    -- Eski frekanstan çıkar
    local oldFreq = playerActiveFrequency[src]
    if oldFreq then
        local oldFreqStr = tostring(oldFreq)
        if stationListeners[oldFreqStr] then
            stationListeners[oldFreqStr][src] = nil
            local count = GetListenerCount(oldFreq)
            BroadcastToFrequencyListeners(oldFreq, 'radiostation:client:updateListeners', count)
        end
    end

    if not stationListeners[freqStr] then
        stationListeners[freqStr] = {}
    end
    stationListeners[freqStr][src] = true
    playerActiveFrequency[src] = frequency

    -- Yeni dinleyici sayısını yayınla
    local count = GetListenerCount(frequency)
    BroadcastToFrequencyListeners(frequency, 'radiostation:client:updateListeners', count)

    -- Eğer çalan müzik varsa dinleyiciye anında senkronize et
    local state = GetOrCreatePlaybackState(freqStr)
    if state.isPlaying and state.url then
        local currentOffset = state.offset
        if state.startedAt > 0 then
            currentOffset = currentOffset + (os.time() - state.startedAt)
        end
        TriggerClientEvent('radiostation:client:syncAudio', src, state.url, state.title, currentOffset, state.volume)
    end
end)

RegisterNetEvent('radiostation:server:unregisterListener', function()
    local src = source
    local oldFreq = playerActiveFrequency[src]
    if oldFreq then
        local oldFreqStr = tostring(oldFreq)
        if stationListeners[oldFreqStr] then
            stationListeners[oldFreqStr][src] = nil
            local count = GetListenerCount(oldFreq)
            BroadcastToFrequencyListeners(oldFreq, 'radiostation:client:updateListeners', count)
        end
        playerActiveFrequency[src] = nil
    end
end)

-- ==================== YAYIN AÇ / KAPAT ====================
RegisterNetEvent('radiostation:server:requestBroadcastToggle', function(frequency)
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    local station = MySQL.single.await('SELECT * FROM radio_stations WHERE frequency = ?', { frequency })
    if not station then
        Notify(src, 'Boyle bir istasyon bulunamadi', 'error')
        return
    end

    local citizenid = player.PlayerData.citizenid
    local isOwner = (station.owner_citizenid == citizenid)
    local isHost = false

    if not isOwner and Config.AllowCoHosts then
        local hostRow = MySQL.single.await('SELECT id FROM radio_hosts WHERE station_id = ? AND citizenid = ?', { station.id, citizenid })
        isHost = (hostRow ~= nil)
    end

    if not isOwner and not isHost then
        Notify(src, 'Bu istasyonda yayin yapma yetkin yok', 'error')
        return
    end

    local freqStr = tostring(frequency)
    local currentBroadcaster = activeBroadcasters[freqStr]

    if currentBroadcaster == nil then
        activeBroadcasters[freqStr] = src
        MySQL.update('UPDATE radio_stations SET is_live = 1 WHERE frequency = ?', { frequency })
        TriggerClientEvent('radiostation:client:setBroadcastState', src, true, frequency)
        BroadcastToFrequencyListeners(frequency, 'radiostation:client:updateStationState', { isLive = true, frequency = frequency })
        Notify(src, ('%s istasyonunda canli yayina basladin!'):format(station.name), 'success')
    elseif currentBroadcaster == src then
        activeBroadcasters[freqStr] = nil
        MySQL.update('UPDATE radio_stations SET is_live = 0 WHERE frequency = ?', { frequency })
        TriggerClientEvent('radiostation:client:setBroadcastState', src, false, frequency)
        BroadcastToFrequencyListeners(frequency, 'radiostation:client:updateStationState', { isLive = false, frequency = frequency })
        Notify(src, 'Yayini sonlandirdin', 'primary')
    else
        Notify(src, 'Bu frekansta su anda baska bir yayinci canli yayinda', 'error')
    end
end)

-- ==================== MÜZİK KONTROLLERİ ====================
RegisterNetEvent('radiostation:server:playTrackNow', function(data)
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)

    state.isPlaying = true
    state.url = data.url
    state.title = data.title or 'Canlı Müzik Parçası'
    state.startedAt = os.time()
    state.offset = 0

    BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:syncAudio', state.url, state.title, 0, state.volume)
    TriggerClientEvent('radiostation:client:syncAudio', src, state.url, state.title, 0, state.volume)
    TriggerClientEvent('radiostation:client:updateTrackInfo', -1, { frequency = data.frequency, track = state })
end)

RegisterNetEvent('radiostation:server:pauseTrack', function(data)
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)
    if state.isPlaying then
        state.isPlaying = false
        state.offset = state.offset + (os.time() - state.startedAt)
        state.startedAt = 0
        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:stopAudio')
    end
end)

RegisterNetEvent('radiostation:server:resumeTrack', function(data)
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)
    if not state.isPlaying and state.url then
        state.isPlaying = true
        state.startedAt = os.time()
        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:syncAudio', state.url, state.title, state.offset, state.volume)
    end
end)

RegisterNetEvent('radiostation:server:stopTrack', function(data)
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)
    state.isPlaying = false
    state.url = nil
    state.title = 'Henüz Parça Seçilmedi'
    state.offset = 0
    state.startedAt = 0
    BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:stopAudio')
end)

-- Şarkı bittiğinde sıradakine geç veya reklam bittiyse önceki şarkıya dön
RegisterNetEvent('radiostation:server:trackFinished', function(data)
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)

    -- Eğer biten parça bir reklamsa ve önceden durdurulmuş bir şarkı varsa, şarkıya kaldığı yerden devam et!
    if state.savedTrackForAd then
        local saved = state.savedTrackForAd
        state.savedTrackForAd = nil
        state.isPlaying = true
        state.url = saved.url
        state.title = saved.title
        state.startedAt = os.time()
        state.offset = saved.offset

        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:syncAudio', state.url, state.title, state.offset, state.volume)
        return
    end

    if #state.queue > 0 then
        local nextTrack = table.remove(state.queue, 1)
        state.isPlaying = true
        state.url = nextTrack.url
        state.title = nextTrack.title
        state.startedAt = os.time()
        state.offset = 0

        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:syncAudio', state.url, state.title, 0, state.volume)
        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:updateQueue', state.queue)
    else
        state.isPlaying = false
        state.url = nil
        state.title = 'Henüz Parça Seçilmedi'
        state.offset = 0
        state.startedAt = 0
        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:stopAudio')
    end
end)

RegisterNetEvent('radiostation:server:skipTrack', function(data)
    TriggerEvent('radiostation:server:trackFinished', data)
end)

RegisterNetEvent('radiostation:server:addTrackToQueue', function(data)
    local src = source
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)

    table.insert(state.queue, {
        url = data.url,
        title = data.title or ('Kuyruk Parçası #' .. (#state.queue + 1))
    })

    BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:updateQueue', state.queue)
    Notify(src, 'Parça sıraya eklendi', 'success')
end)

RegisterNetEvent('radiostation:server:removeQueueTrack', function(data)
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)
    local idx = tonumber(data.index) + 1
    if state.queue[idx] then
        table.remove(state.queue, idx)
        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:updateQueue', state.queue)
    end
end)

RegisterNetEvent('radiostation:server:clearQueue', function(data)
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)
    state.queue = {}
    BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:updateQueue', state.queue)
end)

RegisterNetEvent('radiostation:server:setStationVolume', function(data)
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)
    state.volume = tonumber(data.volume) or 80
    BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:setVolume', state.volume)
end)

RegisterNetEvent('radiostation:server:triggerSfx', function(data)
    BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:playSfx', data.sfx)
end)

-- ==================== 1. İSTEK PARÇA & ANONS SİSTEMİ ====================
local requestCounter = 0

RegisterNetEvent('radiostation:server:submitSongRequest', function(url, message)
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    local currentFreq = playerActiveFrequency[src]
    if not currentFreq then
        Notify(src, 'İstek göndermek için önce bir araçta radyo dinliyor olmalısın!', 'error')
        return
    end

    local freqStr = tostring(currentFreq)
    if not stationRequests[freqStr] then
        stationRequests[freqStr] = {}
    end

    if #stationRequests[freqStr] >= (Config.MaxPendingRequests or 30) then
        Notify(src, 'İstasyonun istek kutusu şu anda dolu, lütfen daha sonra tekrar dene!', 'error')
        return
    end

    requestCounter = requestCounter + 1
    local senderName = player.PlayerData.charinfo.firstname .. ' ' .. player.PlayerData.charinfo.lastname

    local newReq = {
        id = requestCounter,
        senderId = src,
        senderName = senderName,
        url = url,
        title = 'İstek Şarkı',
        note = message or 'Dinleyici İstek Parçası',
        timestamp = os.time()
    }

    table.insert(stationRequests[freqStr], 1, newReq)

    -- İstasyon yayıncısına sesli bildirim ve güncelleme gönder
    local broadcasterSrc = activeBroadcasters[freqStr]
    if broadcasterSrc and GetPlayerPing(broadcasterSrc) > 0 then
        Notify(broadcasterSrc, ('Yeni İstek: %s - "%s"'):format(senderName, message or url), 'primary')
        TriggerClientEvent('radiostation:client:updateRequests', broadcasterSrc, stationRequests[freqStr])
    end

    Notify(src, 'İstek parçan ve anons mesajın DJ masasına iletildi!', 'success')
end)

RegisterNetEvent('radiostation:server:acceptSongRequest', function(data)
    local src = source
    local freqStr = tostring(data.frequency)
    local reqId = tonumber(data.requestId)
    local state = GetOrCreatePlaybackState(freqStr)

    if stationRequests[freqStr] then
        for i, req in ipairs(stationRequests[freqStr]) do
            if req.id == reqId then
                -- Sıraya ekle
                table.insert(state.queue, {
                    url = req.url,
                    title = req.title .. ' (' .. req.senderName .. ')'
                })
                BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:updateQueue', state.queue)

                -- Dinleyiciye onay bildirimi
                if req.senderId and GetPlayerPing(req.senderId) > 0 then
                    Notify(req.senderId, 'İstek parçan DJ tarafından onaylandı ve çalma sırasına alındı!', 'success')
                end

                table.remove(stationRequests[freqStr], i)
                break
            end
        end
        TriggerClientEvent('radiostation:client:updateRequests', src, stationRequests[freqStr])
    end
end)

RegisterNetEvent('radiostation:server:rejectSongRequest', function(data)
    local src = source
    local freqStr = tostring(data.frequency)
    local reqId = tonumber(data.requestId)

    if stationRequests[freqStr] then
        for i, req in ipairs(stationRequests[freqStr]) do
            if req.id == reqId then
                if req.senderId and GetPlayerPing(req.senderId) > 0 then
                    Notify(req.senderId, 'İstek parçan DJ tarafından onaylanmadı.', 'error')
                end
                table.remove(stationRequests[freqStr], i)
                break
            end
        end
        TriggerClientEvent('radiostation:client:updateRequests', src, stationRequests[freqStr])
    end
end)

RegisterNetEvent('radiostation:server:clearSongRequests', function(data)
    local src = source
    local freqStr = tostring(data.frequency)
    stationRequests[freqStr] = {}
    TriggerClientEvent('radiostation:client:updateRequests', src, {})
end)

-- ==================== 2. CANLI YAYINA KONUK / CALLER BAĞLAMA ====================
RegisterNetEvent('radiostation:server:connectLiveGuest', function(data)
    local src = source
    local targetId = tonumber(data.targetId)
    local freqStr = tostring(data.frequency)

    if not targetId or targetId == src then
        Notify(src, 'Geçersiz oyuncu ID', 'error')
        return
    end

    local targetPlayer = QBX:GetPlayer(targetId)
    if not targetPlayer then
        Notify(src, 'Oyuncu sunucuda bulunamadı', 'error')
        return
    end

    local station = MySQL.single.await('SELECT name FROM radio_stations WHERE frequency = ?', { data.frequency })
    local stationName = station and station.name or 'Radyo İstasyonu'

    stationGuests[freqStr] = targetId

    -- Konuğun mikrofonunu yayına bağla
    TriggerClientEvent('radiostation:client:setAsLiveGuest', targetId, true, data.frequency, stationName)
    Notify(targetId, ('%s istasyonunda CANLI YAYINA bağlandın! Mikrofonun tüm şehre açık.'):format(stationName), 'success')
    Notify(src, ('%s (ID: %s) canlı yayına konuk olarak bağlandı!'):format(targetPlayer.PlayerData.charinfo.firstname, targetId), 'success')

    TriggerClientEvent('radiostation:client:updateGuest', src, {
        id = targetId,
        name = targetPlayer.PlayerData.charinfo.firstname .. ' ' .. targetPlayer.PlayerData.charinfo.lastname
    })
end)

RegisterNetEvent('radiostation:server:disconnectLiveGuest', function(data)
    local src = source
    local freqStr = tostring(data.frequency)
    local guestSrc = stationGuests[freqStr]

    if guestSrc and GetPlayerPing(guestSrc) > 0 then
        TriggerClientEvent('radiostation:client:setAsLiveGuest', guestSrc, false)
        Notify(guestSrc, 'Canlı yayın bağlantın DJ tarafından sonlandırıldı.', 'primary')
    end

    stationGuests[freqStr] = nil
    Notify(src, 'Canlı konuk bağlantısı kesildi.', 'primary')
    TriggerClientEvent('radiostation:client:updateGuest', src, nil)
end)

-- ==================== 4. HAZIR ÇALMA LİSTELERİ (PLAYLISTS) ====================
RegisterNetEvent('radiostation:server:createPlaylist', function(data)
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    local station = MySQL.single.await('SELECT id FROM radio_stations WHERE frequency = ?', { data.frequency })
    if not station then return end

    local tracksJson = json.encode(data.tracks or {})
    MySQL.insert.await('INSERT INTO radio_playlists (station_id, name, tracks) VALUES (?, ?, ?)', {
        station.id, data.name or 'Yeni Çalma Listesi', tracksJson
    })

    Notify(src, ('"%s" çalma listesi başarıyla kaydedildi!'):format(data.name), 'success')

    -- Güncel listeleri geri gönder
    local playlists = MySQL.query.await('SELECT id, name, tracks FROM radio_playlists WHERE station_id = ?', { station.id }) or {}
    local formatted = {}
    for _, pl in ipairs(playlists) do
        local dec = json.decode(pl.tracks or '[]') or {}
        table.insert(formatted, { id = pl.id, name = pl.name, tracks = dec, count = #dec })
    end
    TriggerClientEvent('radiostation:client:updatePlaylists', src, formatted)
end)

RegisterNetEvent('radiostation:server:addTrackToPlaylist', function(data)
    local src = source
    local plId = tonumber(data.playlistId)
    local station = MySQL.single.await('SELECT id FROM radio_stations WHERE frequency = ?', { data.frequency })
    if not station or not plId then return end

    local row = MySQL.single.await('SELECT tracks, name FROM radio_playlists WHERE id = ? AND station_id = ?', { plId, station.id })
    if not row then return end

    local tracks = json.decode(row.tracks or '[]') or {}
    table.insert(tracks, {
        title = data.title or 'Yeni Şarkı',
        url = data.url or ''
    })

    MySQL.update.await('UPDATE radio_playlists SET tracks = ? WHERE id = ?', { json.encode(tracks), plId })
    Notify(src, ('Şarkı "%s" listesine eklendi!'):format(row.name), 'success')

    local playlists = MySQL.query.await('SELECT id, name, tracks FROM radio_playlists WHERE station_id = ?', { station.id }) or {}
    local formatted = {}
    for _, pl in ipairs(playlists) do
        local dec = json.decode(pl.tracks or '[]') or {}
        table.insert(formatted, { id = pl.id, name = pl.name, tracks = dec, count = #dec })
    end
    TriggerClientEvent('radiostation:client:updatePlaylists', src, formatted)
end)

RegisterNetEvent('radiostation:server:removeTrackFromPlaylist', function(data)
    local src = source
    local plId = tonumber(data.playlistId)
    local trackIndex = tonumber(data.trackIndex) + 1
    local station = MySQL.single.await('SELECT id FROM radio_stations WHERE frequency = ?', { data.frequency })
    if not station or not plId or not trackIndex then return end

    local row = MySQL.single.await('SELECT tracks FROM radio_playlists WHERE id = ? AND station_id = ?', { plId, station.id })
    if not row then return end

    local tracks = json.decode(row.tracks or '[]') or {}
    if tracks[trackIndex] then
        table.remove(tracks, trackIndex)
        MySQL.update.await('UPDATE radio_playlists SET tracks = ? WHERE id = ?', { json.encode(tracks), plId })
    end

    local playlists = MySQL.query.await('SELECT id, name, tracks FROM radio_playlists WHERE station_id = ?', { station.id }) or {}
    local formatted = {}
    for _, pl in ipairs(playlists) do
        local dec = json.decode(pl.tracks or '[]') or {}
        table.insert(formatted, { id = pl.id, name = pl.name, tracks = dec, count = #dec })
    end
    TriggerClientEvent('radiostation:client:updatePlaylists', src, formatted)
end)

RegisterNetEvent('radiostation:server:deletePlaylist', function(data)
    local src = source
    local plId = tonumber(data.playlistId)
    local station = MySQL.single.await('SELECT id FROM radio_stations WHERE frequency = ?', { data.frequency })
    if not station or not plId then return end

    MySQL.query.await('DELETE FROM radio_playlists WHERE id = ? AND station_id = ?', { plId, station.id })
    Notify(src, 'Çalma listesi silindi', 'primary')

    local playlists = MySQL.query.await('SELECT id, name, tracks FROM radio_playlists WHERE station_id = ?', { station.id }) or {}
    local formatted = {}
    for _, pl in ipairs(playlists) do
        local dec = json.decode(pl.tracks or '[]') or {}
        table.insert(formatted, { id = pl.id, name = pl.name, tracks = dec, count = #dec })
    end
    TriggerClientEvent('radiostation:client:updatePlaylists', src, formatted)
end)

RegisterNetEvent('radiostation:server:loadPlaylistToQueue', function(data)
    local src = source
    local plId = tonumber(data.playlistId)
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)

    local row = MySQL.single.await('SELECT tracks, name FROM radio_playlists WHERE id = ?', { plId })
    if not row then return end

    local tracks = json.decode(row.tracks or '[]') or {}
    for _, t in ipairs(tracks) do
        table.insert(state.queue, t)
    end

    BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:updateQueue', state.queue)
    Notify(src, ('"%s" listesinden %s şarkı sıraya eklendi!'):format(row.name, #tracks), 'success')
end)

-- ==================== 5. REKLAM KUŞAĞI & SPONSORLUKLAR ====================
RegisterNetEvent('radiostation:server:createRadioAd', function(data)
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    local station = MySQL.single.await('SELECT id FROM radio_stations WHERE frequency = ?', { data.frequency })
    if not station then return end

    MySQL.insert.await('INSERT INTO radio_ads (station_id, name, audio_url, sponsor, tagline) VALUES (?, ?, ?, ?, ?)', {
        station.id, data.sponsor or 'Sponsor Reklamı', data.url or '', data.sponsor or 'Sponsor', data.tagline or 'Radyo Sponsorluğu'
    })

    Notify(src, ('"%s" reklamı başarıyla listeye eklendi!'):format(data.sponsor), 'success')

    local ads = MySQL.query.await('SELECT id, name, audio_url, sponsor, tagline FROM radio_ads WHERE station_id IS NULL OR station_id = ?', { station.id }) or {}
    TriggerClientEvent('radiostation:client:updateAds', src, ads)
end)

RegisterNetEvent('radiostation:server:playRadioAd', function(data)
    local src = source
    local freqStr = tostring(data.frequency)
    local state = GetOrCreatePlaybackState(freqStr)

    local sponsor = data.sponsor or 'Sponsor'
    local tagline = data.tagline or 'Radyo Sponsorluğu'
    local audioUrl = data.url or ''

    if data.adId then
        local ad = MySQL.single.await('SELECT * FROM radio_ads WHERE id = ?', { tonumber(data.adId) })
        if ad then
            sponsor = ad.sponsor
            tagline = ad.tagline
            audioUrl = ad.audio_url
        end
    end

    -- 1. Halihazırda çalan şarkı varsa saniyesini kaydet (Reklam bitince devam etmek için)
    if state.isPlaying and state.url and not state.isAdPlaying then
        local currentOffset = state.offset
        if state.startedAt > 0 then
            currentOffset = currentOffset + (os.time() - state.startedAt)
        end
        state.savedTrackForAd = {
            url = state.url,
            title = state.title,
            offset = currentOffset,
            volume = state.volume
        }
    end

    if audioUrl and audioUrl:len() > 8 and (audioUrl:find('http://') or audioUrl:find('https://') or audioUrl:find('youtu')) then
        state.isPlaying = true
        state.isAdPlaying = true
        state.url = audioUrl
        state.title = '📢 [REKLAM] ' .. sponsor .. ' - ' .. tagline
        state.startedAt = os.time()
        state.offset = 0
        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:syncAudio', state.url, state.title, 0, state.volume)
        TriggerClientEvent('radiostation:client:syncAudio', src, state.url, state.title, 0, state.volume)
    else
        -- Dahili FM Radio Jingle Efektini Yayına Ver
        state.isAdPlaying = true
        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:playSfx', 'radiojingle')
        BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:showSongHud', {
            station = '📢 ' .. sponsor .. ' • SPONSOR',
            title = tagline
        })

        -- Jingle efektinden 4.5 saniye sonra eski şarkıyı kaldığı saniyeden otomatik devam ettir
        if state.savedTrackForAd then
            SetTimeout(4500, function()
                local curState = stationPlaybackState[freqStr]
                if curState and curState.savedTrackForAd then
                    local saved = curState.savedTrackForAd
                    curState.savedTrackForAd = nil
                    curState.isPlaying = true
                    curState.isAdPlaying = false
                    curState.url = saved.url
                    curState.title = saved.title
                    curState.startedAt = os.time()
                    curState.offset = saved.offset
                    BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:syncAudio', curState.url, curState.title, curState.offset, curState.volume)
                end
            end)
        else
            state.isAdPlaying = false
        end
    end

    Notify(src, ('"%s" sponsor reklamı yayına verildi!'):format(sponsor), 'success')
end)

-- ==================== 6. ÖZEL İSTASYON LOGOSU ====================
RegisterNetEvent('radiostation:server:updateStationLogo', function(data)
    local src = source
    local logoUrl = tostring(data.logoUrl or '')
    local station = MySQL.single.await('SELECT id FROM radio_stations WHERE frequency = ?', { data.frequency })
    if not station then return end

    MySQL.update.await('UPDATE radio_stations SET logo_url = ? WHERE id = ?', { logoUrl, station.id })
    Notify(src, 'İstasyon logosu başarıyla güncellendi!', 'success')

    BroadcastToFrequencyListeners(data.frequency, 'radiostation:client:updateStationLogo', { frequency = data.frequency, logo = logoUrl })
end)

-- ==================== CO-HOST YÖNETİMİ ====================
local function GetOwnedStation(citizenid)
    return MySQL.single.await('SELECT * FROM radio_stations WHERE owner_citizenid = ?', { citizenid })
end

RegisterNetEvent('radiostation:server:addHost', function(targetId)
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    local targetPlayer = QBX:GetPlayer(targetId)
    if not targetPlayer then
        Notify(src, 'Oyuncu bulunamadi', 'error')
        return
    end

    local station = GetOwnedStation(player.PlayerData.citizenid)
    if not station then
        Notify(src, 'Senin bir istasyonun yok', 'error')
        return
    end

    if not Config.AllowCoHosts then
        Notify(src, 'Co-host ozelligi bu sunucuda kapali', 'error')
        return
    end

    local targetCitizenid = targetPlayer.PlayerData.citizenid

    if targetCitizenid == station.owner_citizenid then
        Notify(src, 'Zaten istasyonun sahibisin', 'error')
        return
    end

    local existing = MySQL.single.await('SELECT id FROM radio_hosts WHERE station_id = ? AND citizenid = ?', {
        station.id, targetCitizenid
    })
    if existing then
        Notify(src, 'Bu oyuncu zaten co-host', 'error')
        return
    end

    MySQL.insert.await('INSERT INTO radio_hosts (station_id, citizenid) VALUES (?, ?)', {
        station.id, targetCitizenid
    })

    Notify(src, ('%s co-host olarak eklendi'):format(targetPlayer.PlayerData.charinfo.firstname), 'success')
    Notify(targetId, ('%s istasyonunda co-host oldun'):format(station.name), 'success')

    local hosts = MySQL.query.await('SELECT citizenid FROM radio_hosts WHERE station_id = ?', { station.id }) or {}
    local formattedHosts = {}
    for _, h in ipairs(hosts) do
        local hp = QBX:GetPlayerByCitizenId(h.citizenid)
        local hName = h.citizenid
        if hp and hp.PlayerData and hp.PlayerData.charinfo then
            hName = hp.PlayerData.charinfo.firstname .. ' ' .. hp.PlayerData.charinfo.lastname
        end
        table.insert(formattedHosts, { citizenid = h.citizenid, name = hName })
    end
    TriggerClientEvent('radiostation:client:updateHosts', src, formattedHosts)
end)

RegisterNetEvent('radiostation:server:removeHost', function(targetId)
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    local station = GetOwnedStation(player.PlayerData.citizenid)
    if not station then
        Notify(src, 'Senin bir istasyonun yok', 'error')
        return
    end

    local targetCitizenid = tostring(targetId)
    local numId = tonumber(targetId)
    if numId and numId > 0 and numId < 1000 then
        local targetPlayer = QBX:GetPlayer(numId)
        if targetPlayer then
            targetCitizenid = targetPlayer.PlayerData.citizenid
        end
    end

    local deleted = MySQL.query.await('DELETE FROM radio_hosts WHERE station_id = ? AND citizenid = ?', {
        station.id, targetCitizenid
    })

    if deleted and deleted.affectedRows and deleted.affectedRows > 0 then
        Notify(src, 'Co-host cikarildi', 'success')
    else
        Notify(src, 'Bu oyuncu co-host listesinde bulunamadi', 'error')
    end

    local hosts = MySQL.query.await('SELECT citizenid FROM radio_hosts WHERE station_id = ?', { station.id }) or {}
    local formattedHosts = {}
    for _, h in ipairs(hosts) do
        local hp = QBX:GetPlayerByCitizenId(h.citizenid)
        local hName = h.citizenid
        if hp and hp.PlayerData and hp.PlayerData.charinfo then
            hName = hp.PlayerData.charinfo.firstname .. ' ' .. hp.PlayerData.charinfo.lastname
        end
        table.insert(formattedHosts, { citizenid = h.citizenid, name = hName })
    end
    TriggerClientEvent('radiostation:client:updateHosts', src, formattedHosts)
end)

RegisterNetEvent('radiostation:server:requestHostList', function()
    local src = source
    local player = QBX:GetPlayer(src)
    if not player then return end

    local station = GetOwnedStation(player.PlayerData.citizenid)
    if not station then
        Notify(src, 'Senin bir istasyonun yok', 'error')
        return
    end

    local hosts = MySQL.query.await('SELECT citizenid FROM radio_hosts WHERE station_id = ?', { station.id })
    TriggerClientEvent('radiostation:client:receiveHostList', src, station.name, hosts or {})
end)

-- ==================== OYUNCU AYRILINCA TEMİZLİK ====================
AddEventHandler('playerDropped', function()
    local src = source

    local oldFreq = playerActiveFrequency[src]
    if oldFreq then
        local oldFreqStr = tostring(oldFreq)
        if stationListeners[oldFreqStr] then
            stationListeners[oldFreqStr][src] = nil
            local count = GetListenerCount(oldFreq)
            BroadcastToFrequencyListeners(oldFreq, 'radiostation:client:updateListeners', count)
        end
        playerActiveFrequency[src] = nil
    end

    for frequency, broadcasterSrc in pairs(activeBroadcasters) do
        if broadcasterSrc == src then
            activeBroadcasters[frequency] = nil
            MySQL.update('UPDATE radio_stations SET is_live = 0 WHERE frequency = ?', { frequency })
            BroadcastToFrequencyListeners(frequency, 'radiostation:client:updateStationState', { isLive = false, frequency = frequency })
        end
    end

    for frequency, guestSrc in pairs(stationGuests) do
        if guestSrc == src then
            stationGuests[frequency] = nil
        end
    end
end)

-- ==================== VERİTABANI OTOMATİK TABLO VE REKLAM KURULUMU ====================
local function InitializeDatabase()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `radio_stations` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `frequency` VARCHAR(20) NOT NULL UNIQUE,
            `name` VARCHAR(30) NOT NULL,
            `owner_citizenid` VARCHAR(50) NOT NULL,
            `is_live` TINYINT(1) NOT NULL DEFAULT 0,
            `logo_url` VARCHAR(255) DEFAULT '',
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
    ]], {}, function()
        -- Logo sütunu yoksa ekle
        MySQL.query([[
            ALTER TABLE `radio_stations` ADD COLUMN IF NOT EXISTS `logo_url` VARCHAR(255) DEFAULT '';
        ]], {})

        MySQL.query([[
            CREATE TABLE IF NOT EXISTS `radio_hosts` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `station_id` INT NOT NULL,
                `citizenid` VARCHAR(50) NOT NULL,
                FOREIGN KEY (`station_id`) REFERENCES `radio_stations`(`id`) ON DELETE CASCADE
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
        ]], {})

        MySQL.query([[
            CREATE TABLE IF NOT EXISTS `radio_playlists` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `station_id` INT NOT NULL,
                `name` VARCHAR(50) NOT NULL,
                `tracks` LONGTEXT NOT NULL,
                `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (`station_id`) REFERENCES `radio_stations`(`id`) ON DELETE CASCADE
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
        ]], {})

        MySQL.query([[
            CREATE TABLE IF NOT EXISTS `radio_ads` (
                `id` INT AUTO_INCREMENT PRIMARY KEY,
                `station_id` INT DEFAULT NULL,
                `name` VARCHAR(50) NOT NULL,
                `audio_url` VARCHAR(255) NOT NULL,
                `sponsor` VARCHAR(50) NOT NULL,
                `tagline` VARCHAR(100) NOT NULL
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
        ]], {}, function()
            -- Varsayılan Reklamları Ekle
            MySQL.scalar('SELECT COUNT(*) FROM radio_ads', {}, function(count)
                if count == 0 then
                    MySQL.insert([[
                        INSERT INTO `radio_ads` (`name`, `audio_url`, `sponsor`, `tagline`) VALUES
                        ('Benny\'s Modifiye', 'https://cdn.discordapp.com/attachments/sounds/bennys.mp3', 'Benny\'s Motorworks', 'Şehrin En İyi Modifiye & Mekanik Atölyesi'),
                        ('Bahama Mamas Kulüp', 'https://cdn.discordapp.com/attachments/sounds/bahama.mp3', 'Bahama Mamas West', 'Los Santos\'un Kalbinde Gece Hayatı & Kokteyller'),
                        ('Diamond Casino', 'https://cdn.discordapp.com/attachments/sounds/casino.mp3', 'The Diamond Casino', 'Lüksün, Eğlencenin ve Büyük Kazancın Adresi'),
                        ('Burger Shot Lezzet', 'https://cdn.discordapp.com/attachments/sounds/burgershot.mp3', 'Burger Shot', 'Sıcak, Lezzetli ve Işık Hızında Hamburgerler'),
                        ('Los Santos Customs', 'https://cdn.discordapp.com/attachments/sounds/lscustoms.mp3', 'Los Santos Customs', 'Performans Parçaları & Özel Araç Kaplamaları');
                    ]])
                end
            end)

            MySQL.update('UPDATE radio_stations SET is_live = 0', {})
            print('^2[qbx_radiostation]^7 Veritabanı tabloları, çalma listeleri ve reklam kuşakları hazır!^0')
        end)
    end)
end

MySQL.ready(function()
    InitializeDatabase()
end)

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        InitializeDatabase()
    end
end)
