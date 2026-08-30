Config = {}

-- ============================================
-- VOICE SISTEMI SECIMI
-- 'pma-voice-call'  : (ÖNERİLEN) mm_radio ve el telsizlerini ASLA bozmaz, telsiz listeleriyle çakışmaz.
-- 'pma-voice-radio' : Geleneksel pma-voice telsiz kanalı modu.
-- 'saltychat'       : SaltyChat entegrasyonu.
-- 'mumble-voip'     : Mumble-VoIP entegrasyonu.
-- 'none'            : Sadece Müzik & Soundboard akışı (ses kanalı yönlendirmesi kapalı).
-- ============================================
Config.VoiceSystem = 'pma-voice-call'

-- Frekans ayarlari
Config.MinFrequency = 1        -- en dusuk frekans degeri (orn: 1.0)
Config.MaxFrequency = 999.9    -- en yuksek frekans degeri
Config.MaxStationNameLength = 30

-- Komutlar (istersen degistir)
Config.Commands = {
    createStation = 'radyokur',      -- /radyokur [isim] [frekans]
    tuneStation   = 'radyoayarla',   -- /radyoayarla [frekans]
    stopListening = 'radyodurdur',   -- /radyodurdur
    toggleBroadcast = 'radyoyayin',  -- /radyoyayin (sadece sahip/host)
    stationList   = 'radyolistesi',  -- /radyolistesi
    addHost       = 'radyohostekle', -- /radyohostekle [oyuncu id] (sadece sahip)
    removeHost    = 'radyohostcikar',-- /radyohostcikar [oyuncu id] (sadece sahip)
    listHosts     = 'radyohostlar',  -- /radyohostlar (sadece sahip)
    djPanel       = 'djpanel',       -- /djpanel (DJ Stüdyo & Müzik Paneli)
    requestSong   = 'istek'          -- /istek [YouTube Linki/Şarkı] [Mesajınız]
}

-- DJ Müzik & Ses Mikseri Ayarları
Config.DefaultMusicVolume = 80       -- Varsayılan müzik sesi (0-100)
Config.EnableDucking = true          -- DJ mikrofonda konuşunca arka plan müziği otomatik kısılsın mı
Config.DuckingVolumeMultiplier = 0.25 -- Kısılma oranı (%25)

-- İstek Parça Sistemi
Config.EnableSongRequests = true
Config.MaxPendingRequests = 30

-- Yayin yapma yetkisi: sadece sahip mi, yoksa host eklenenler de yapabilir mi
Config.AllowCoHosts = true

-- Bir oyuncu ayni anda kac istasyon kurabilir
Config.MaxStationsPerPlayer = 1

-- Istasyon kurmak icin item gereksinimi (opsiyonel, false ise kapali)
-- QBox item sistemi ile uyumlu, item adini config'den degistirebilirsin
Config.RequireItemToCreate = false
Config.RequiredItem = 'radio_transmitter'

-- ============================================
-- RADYO SABOTAJ & GUVENLIK AYARLARI
-- ============================================
-- Normal telsiz frekanslarindan (orn: 1-500) tamamen ayirmak icin ozel kanal ofseti.
-- Boylece elinde telsiz olan biri 104.5 yazsa bile DJ yayin kanalina sizamaz.
Config.RadioChannelOffset = 10000

-- Dinleyicilerin yayin kanalinda telsiz tusuyla konusmasini engelle (Tek tarafli dinleme)
-- Sadece /radyoyayin veya DJ Panelinden ON AIR olan DJ ve yetkili Co-Hostlar konusabilir.
Config.BlockListenerRadioTalk = true

-- Debug loglari (gelistirme asamasinda ac, sonra kapat)
Config.Debug = false

-- ============================================
-- ARAC RADYOSU ENTEGRASYONU
-- ============================================
-- SADECE ARAC ICINDE DINLEME MODU:
-- true ise: Oyuncular sadece araba icindeyken radyo dinleyebilir, aractan inince radyo otomatik kapanir.
Config.VehicleOnlyListening = true

-- GTA'nin native radyo carkindaki mevcut istasyonlardan BIRINI, bizim
-- "Ozel Yayin" slotumuz olarak kullaniyoruz. Oyuncu arabada radyo carkindan
-- bu istasyonu secince, gercek GTA muzigi susturulur ve oyuncu, o an
-- /radyoayarla ile ayarladigi frekansi (telsiz/voice kanali) dinlemeye
-- baslar. Boylece "araba radyosu" hissi, sunucuya ek yuk bindirmeden verilir.
--
-- Asagidaki istasyon adini, oyuncularinin pek kullanmadigi bir istasyonla
-- degistirebilirsin. Tam liste: https://docs.fivem.net/docs/game-references/radiostations/
Config.VehicleRadioSlot = 'RADIO_04_PUNK'  -- "Ozel Yayin" olarak kullanilacak istasyon

-- Aracin radyo durumunu kontrol etme sikligi (ms). Dusuk deger = daha hizli
-- tepki ama biraz daha fazla performans maliyeti.
Config.VehicleRadioPollMs = 1000

-- Oyuncu arac radyosundan ozel yayina gecip henuz /radyoayarla yapmadiysa
-- gosterilecek uyari
Config.NoFrequencySetWarning = 'Once /radyoayarla [frekans] ile bir yayin sec'
