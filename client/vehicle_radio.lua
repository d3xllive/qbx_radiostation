--[[
    VehicleRadioBridge (Gelişmiş Araç İçi Radyo Takipçisi)
    ------------------------------------------------------------
    1. Oyuncu araca bindiğinde veya araçtayken radyo dinleyebilir.
    2. Araçtan inildiği anda yayın, ses ve telsiz kanalı ANINDA kesilir.
    3. Araç radyosu kapatıldığında veya GTA radyo çarkından başka bir
       kanala geçildiğinde yayın otomatik olarak durdurulur.
]]

local wasInVehicle = false
local lastStation = nil

local function StartVehicleRadioWatcher()
    CreateThread(function()
        while true do
            local ped = PlayerPedId()
            local vehicle = GetVehiclePedIsIn(ped, false)

            if vehicle ~= 0 and not IsEntityDead(ped) then
                -- Oyuncu bir aracın içinde
                wasInVehicle = true

                local radioOn = IsVehicleRadioOn(vehicle)
                local currentStation = GetPlayerRadioStationName()

                if not radioOn or currentStation == 'OFF' then
                    -- Araç radyosu GTA üzerinden kapatıldı
                    if RadioBridge.GetCurrentFrequency() ~= nil and not RadioBridge.IsBroadcasting() then
                        RadioBridge.LeaveFrequency()
                        TriggerServerEvent('radiostation:server:unregisterListener')
                        if Config.Debug then
                            print('[radiostation] Araç radyosu kapatıldı, radyo yayını kesildi')
                        end
                    end
                elseif currentStation ~= Config.VehicleRadioSlot then
                    -- Oyuncu GTA radyosunda başka bir istasyona geçti (örn: Los Santos Rock Radio)
                    if lastStation == Config.VehicleRadioSlot and RadioBridge.GetCurrentFrequency() ~= nil and not RadioBridge.IsBroadcasting() then
                        RadioBridge.LeaveFrequency()
                        TriggerServerEvent('radiostation:server:unregisterListener')
                        if Config.Debug then
                            print('[radiostation] GTA radyosunda başka istasyona geçildi, radyo yayını kesildi')
                        end
                    end
                elseif currentStation == Config.VehicleRadioSlot then
                    -- Oyuncu özel radyo kanalımızda
                    SetVehRadioStation(vehicle, 'OFF') -- GTA varsayılan oyun müziğini sustur
                end

                lastStation = currentStation
                Wait(250) -- Araçtayken 250ms hızlı tepki
            else
                -- Oyuncu araçta değil (araçtan indi veya yaya)
                if wasInVehicle or (Config.VehicleOnlyListening and RadioBridge.GetCurrentFrequency() ~= nil and not RadioBridge.IsBroadcasting()) then
                    wasInVehicle = false
                    lastStation = nil

                    if RadioBridge.GetCurrentFrequency() ~= nil and not RadioBridge.IsBroadcasting() then
                        RadioBridge.LeaveFrequency()
                        TriggerServerEvent('radiostation:server:unregisterListener')

                        if Config.Debug then
                            print('[radiostation] Araçtan inildi, radyo yayını anında sonlandırıldı')
                        end
                    end
                end

                Wait(500)
            end
        end
    end)
end

CreateThread(function()
    StartVehicleRadioWatcher()
end)
