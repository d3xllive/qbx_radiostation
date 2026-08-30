# qbx_radiostation

QBox için profesyonel **Dinamik Radyo İstasyonu, Canlı DJ Stüdyo Paneli ve Senkronize Müzik/Yayın Sistemi**. 
Oyuncular kendi radyo frekanslarını kurar, TGIANN stili modern DJ panelinden YouTube / MP3 müzik çalar, canlı yayın açar, dinleyici isteklerini onaylar, canlı konuk bağlar, hazır çalma listelerini yükler, sponsor reklamlarını yayınlar ve tüm dinleyiciler araç radyosunda milisaniyesine kadar senkronize dinler.

---

## 🌟 Öne Çıkan Özellikler

- 🎨 **TGIANN Stili Modern Dark & Mint UI:** Kömür siyahı (`#151515`) ve Mint Yeşili (`#36FF9F`) şık mağaza teması.
- 💌 **Dinleyici İstek Parça & Anons Sistemi:** Dinleyiciler arabada `/istek [YouTube Linki] [Mesaj]` ile istek yollar; DJ tek tıkla `[Sıraya Al]`, `[Çal]` veya `[Reddet]` yapabilir.
- 📞 **Canlı Yayına Dinleyici / Konuk Bağlama:** DJ, oyuncunun sunucu ID'sini girerek tek tıkla canlı telefon bağlantısı gibi stüdyoya dahil eder; konuğun sesi tüm şehirdeki araç radyolarında duyulur.
- 📁 **Hazır Çalma Listeleri (Preset Playlists):** Club & EDM, Türkçe Rap, Drift & Phonk ve Late Night gibi hazır veya özel listeler tek tıkla kuyruğa aktarılır.
- 📢 **Şehir İçi Reklam Kuşağı & Sponsorluklar:** Benny's, Bahama Mamas, Diamond Casino, Burger Shot gibi sponsor reklamları tek tıkla araç radyolarında yayınlanır.
- 🖼️ **Özel İstasyon Logosu Yükleme:** DJ panelinden girilen görsel URL'si hem panelde hem de dinleyicilerin şarkı HUD kartında radyo logosu olarak görünür.
- 🚗 **Sadece Araç İçi Dinleme Modu:** Yürüyenler dinleyemez, araçtan inildiği anda 250ms içinde müzik ve yayın anında kesilir.
- 🔇 **Dinleyici Mikrofon Koruması:** Dinleyiciler `callMuted` ile dinler; mikrofona konuşsalar bile sesleri yayına gitmez. Ancak arabadaki yanındakiyle (3D proximity) ve el telsiziyle (`mm_radio`) normal konuşmaya devam edebilirler.
- 🎙️ **DJ Masası Mikrofonu (Radio Ducking):** DJ klavyede GTA bas-konuş tuşlarına basmadan panelden konuşur ve konuşurken arka plan müziği otomatik kısılır.
- ⚡ **8'li Soundboard & Jingle Kutusu:** Airhorn, Scratch, Tezahürat, Bass Drop, FM Jingle, Whoosh, Buzzer, Drumroll efektleri.
- 💾 **Otomatik SQL Kurulumu:** Script açıldığında `radio_stations`, `radio_hosts`, `radio_playlists` ve `radio_ads` tablolarını kendisi otomatik oluşturur.

---

## 💻 Komutlar

| Komut | Açıklama |
|---|---|
| `/djpanel` | DJ Stüdyo Kontrol Panelini açar (Sahip & Co-Host) |
| `/istek [Link] [Mesaj]` | Dinleyicilerin çalan istasyona şarkı ve anons isteği göndermesi |
| `/radyokur [isim] [frekans]` | Yeni radyo istasyonu kurar |
| `/radyoayarla [frekans]` | Araç içindeyken belirtilen radyo frekansını açar |
| `/radyodurdur` | Araç radyosunu kapatır |
| `/radyoyayin` | Frekansta canlı yayına başlar/durdurur (DJ / Co-Host) |
| `/radyolistesi` | Aktif radyo istasyonlarını listeler |
| `/radyohostekle [oyuncu id]` | İstasyona co-host ekler (Sahip) |
| `/radyohostcikar [oyuncu id]` | Co-host yetkisini geri alır (Sahip) |
| `/radyohostlar` | İstasyona kayıtlı co-host listesini gösterir |

---

## 🛠️ Kurulum

1. `qbx_radiostation` klasörünü `resources/[NS]/` dizinine koyun.
2. `server.cfg` dosyanıza ekleyin:
   ```cfg
   ensure qbx_radiostation
   ```
3. SQL dosyası çalıştırmanıza gerek yoktur; kaynak başlatıldığında tabloları ve varsayılan reklam kuşaklarını otomatik kurar.
