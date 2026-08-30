--[[
    RadioBridge (Gelişmiş & mm_radio Uyumlu Voice Köprüsü)
    ------------------------------------------------------------
    Bu dosya, Config.VoiceSystem değerine göre ses export'larını
    yönetir ve normal el telsizleri (mm_radio, qb-radio vb.) ile
    kesinlikle çakışmayacak şekilde izole ses iletimi sağlar.

    DİNLEYİCİ KORUMASI (SADECE DİNLEME):
    1. Dinleyiciler ('pma-voice-call' modunda) callMuted = true olarak
       bağlanır. Böylece mikrofondan konuşsalar bile sesleri ASLA yayına
       gitmez (Sadece dinleyebilirler).
    2. Sadece DJ ve yetkili Co-Host'lar (isBroadcasting = true) yayın
       kanalında konuşabilir.
]]

RadioBridge = {}

local currentFrequency = nil
local isBroadcasting = false
local isStudioMicActive = false

-- Frekansı izole edilmiş güvenli yayın kanalına dönüştürür (örn: 104.5 MHz -> 11045)
local function FrequencyToChannel(frequency)
    local offset = Config.RadioChannelOffset or 10000
    local num = tonumber(frequency) or 0
    return offset + math.floor(num * 10)
end

-- ==================== FREKANSA BAĞLANMA (DİNLEME) ====================
function RadioBridge.TuneToFrequency(frequency)
    currentFrequency = frequency
    isBroadcasting = false

    local channel = FrequencyToChannel(frequency)
    local voiceSys = Config.VoiceSystem or 'pma-voice-call'

    if voiceSys == 'pma-voice-call' then
        pcall(function()
            exports['pma-voice']:setCallChannel(channel)
            -- Dinleyicinin yayına ses vermesini kesinlikle engelle (Sadece Dinleme Modu)
            exports['pma-voice']:setVoiceProperty('callMuted', true)
        end)

    elseif voiceSys == 'pma-voice-radio' or voiceSys == 'pma-voice' then
        pcall(function()
            exports['pma-voice']:setRadioChannel(channel)
            exports['pma-voice']:setVoiceProperty('radioEnabled', false)
        end)

    elseif voiceSys == 'saltychat' then
        pcall(function()
            exports['saltychat']:SetPlayerRadioChannel(tostring(channel), false)
        end)

    elseif voiceSys == 'mumble-voip' then
        pcall(function()
            exports['mumble-voip']:setRadioChannel(channel)
        end)
    end

    if Config.Debug then
        print(('[radiostation] %s frekansına bağlandı (Sistem: %s, Kanal: %s)'):format(tostring(frequency), voiceSys, tostring(channel)))
    end
end

-- ==================== FREKANSTAN AYRILMA ====================
function RadioBridge.LeaveFrequency()
    local voiceSys = Config.VoiceSystem or 'pma-voice-call'

    if voiceSys == 'pma-voice-call' then
        pcall(function()
            exports['pma-voice']:setCallChannel(0)
            exports['pma-voice']:setVoiceProperty('callMuted', false)
        end)

    elseif voiceSys == 'pma-voice-radio' or voiceSys == 'pma-voice' then
        pcall(function()
            exports['pma-voice']:setRadioChannel(0)
            exports['pma-voice']:setVoiceProperty('radioEnabled', true)
        end)

    elseif voiceSys == 'saltychat' then
        pcall(function()
            exports['saltychat']:SetPlayerRadioChannel('', false)
        end)

    elseif voiceSys == 'mumble-voip' then
        pcall(function()
            exports['mumble-voip']:setRadioChannel(0)
        end)
    end

    currentFrequency = nil
    isBroadcasting = false
    isStudioMicActive = false

    -- NUI Sesini anında kes
    SendNUIMessage({ action = 'stopAudio' })

    if Config.Debug then
        print('[radiostation] Frekanstan ayrilindi, ses durduruldu')
    end
end

-- ==================== YAYINCI (ON AIR / BROADCAST) MODU ====================
function RadioBridge.SetBroadcasting(state, frequency)
    isBroadcasting = state
    currentFrequency = frequency

    if not state then
        RadioBridge.LeaveFrequency()
        return
    end

    local channel = FrequencyToChannel(frequency)
    local voiceSys = Config.VoiceSystem or 'pma-voice-call'

    if voiceSys == 'pma-voice-call' then
        pcall(function()
            exports['pma-voice']:setCallChannel(channel)
            -- Yayıncı/DJ konuşabilir (callMuted = false)
            exports['pma-voice']:setVoiceProperty('callMuted', false)
        end)

    elseif voiceSys == 'pma-voice-radio' or voiceSys == 'pma-voice' then
        pcall(function()
            exports['pma-voice']:setRadioChannel(channel)
            exports['pma-voice']:setVoiceProperty('radioEnabled', true)
        end)

    elseif voiceSys == 'saltychat' then
        pcall(function()
            exports['saltychat']:SetPlayerRadioChannel(tostring(channel), true)
        end)

    elseif voiceSys == 'mumble-voip' then
        pcall(function()
            exports['mumble-voip']:setRadioChannel(channel)
        end)
    end

    if Config.Debug then
        print(('[radiostation] Canlı yayın modu: %s (Kanal: %s)'):format(tostring(state), tostring(channel)))
    end
end

-- ==================== STÜDYO MİKROFONU (CANLI ANONS) ====================
function RadioBridge.SetStudioMic(state)
    if not isBroadcasting and state then
        return
    end

    isStudioMicActive = state
    local voiceSys = Config.VoiceSystem or 'pma-voice-call'

    if voiceSys == 'pma-voice-call' then
        pcall(function()
            -- DJ mikrofonu açıkken konuşabilir, kapalıyken sessiz
            exports['pma-voice']:setVoiceProperty('callMuted', not state)
        end)
    elseif voiceSys == 'pma-voice-radio' or voiceSys == 'pma-voice' then
        pcall(function()
            if exports['pma-voice'] and exports['pma-voice'].setRadioTalking then
                exports['pma-voice']:setRadioTalking(state)
            end
        end)
    elseif voiceSys == 'saltychat' then
        pcall(function()
            if exports['saltychat'] and exports['saltychat'].SetRadioSpeaker then
                exports['saltychat']:SetRadioSpeaker(state)
            end
        end)
    end

    -- Mikrofon açıldığında arka plan müziğini kıs (Radio Ducking)
    if Config.EnableDucking then
        SendNUIMessage({ action = 'setDucking', ducked = state })
    end

    if Config.Debug then
        print(('[radiostation] Stüdyo mikrofonu durumu: %s'):format(tostring(state)))
    end
end

function RadioBridge.SetLiveGuestMode(state, frequency)
    local voiceSys = Config.VoiceSystem or 'pma-voice-call'

    if state then
        currentFrequency = frequency
        local channel = FrequencyToChannel(frequency)
        if voiceSys == 'pma-voice-call' then
            pcall(function()
                exports['pma-voice']:setCallChannel(channel)
                exports['pma-voice']:setVoiceProperty('callMuted', false) -- Konuğun sesi yayına gider
            end)
        elseif voiceSys == 'pma-voice-radio' or voiceSys == 'pma-voice' then
            pcall(function()
                exports['pma-voice']:setRadioChannel(channel)
                exports['pma-voice']:setVoiceProperty('radioEnabled', true)
            end)
        end
    else
        RadioBridge.LeaveFrequency()
    end
end

function RadioBridge.IsStudioMicActive()
    return isStudioMicActive
end

function RadioBridge.GetCurrentFrequency()
    return currentFrequency
end

function RadioBridge.IsBroadcasting()
    return isBroadcasting
end
