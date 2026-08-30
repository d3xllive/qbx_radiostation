<div align="center">

  <h1>📻 D3XL Dynamic Radio & Live DJ Studio V1</h1>

  <p><strong>Ultra Modern Synchronized Radio Station, Live DJ Mixer & Dynamic Vehicle Broadcasting for FiveM</strong></p>

  <p><em>Inspired by tgiann.com aesthetics with <code>#36FF9F</code> Neon Mint Studio UI & High-Precision Audio Engine</em></p>

  <p>
    <a href="https://fivem.net"><img src="https://img.shields.io/badge/FIVEM-B3751+-orange.svg?style=for-the-badge&logo=fivem&logoColor=white" alt="FiveM"></a>
    <a href="https://github.com/Qbox-project"><img src="https://img.shields.io/badge/FRAMEWORK-QBOX%20%7C%20QBCORE-blue.svg?style=for-the-badge&logo=lua&logoColor=white" alt="Framework"></a>
    <a href="https://github.com/d3xllive/qbx_radiostation"><img src="https://img.shields.io/badge/VOICE-PMA--VOICE%20%7C%20SALTYCHAT-36FF9F.svg?style=for-the-badge&logo=podcast&logoColor=black" alt="Voice"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/LICENSE-MIT-brightgreen.svg?style=for-the-badge" alt="License"></a>
  </p>

</div>

---

## ✨ Key Features

* 🎧 **Studio Grade DJ Mixing Console (NUI):** Minimalist dark & mint studio table with real-time VU visualizers, volume faders, radio ducking, and dual-mode studio microphone.
* 🎵 **Sub-Millisecond Synced Audio:** Stream YouTube links, YouTube shorts, or direct MP3 audio seamlessly synced across all vehicles and studio consoles with zero desync.
* 💌 **Listener Song Requests & Shoutouts (`/istek`):** In-car listeners submit requests & custom messages directly to the DJ. The DJ can approve, queue, or play instantly with 1-click.
* 📞 **Live Caller / Guest Patching:** Patch any player ID directly into the live broadcast stream as an on-air telephone guest—their voice is broadcast to all car radios across the map.
* 📁 **Custom Playlist Manager:** Full in-game playlist creator! Create unlimited playlists (e.g. *Club EDM, Turkish Rap, Late Night*), add songs with titles, and load entire sets into the broadcast queue with 1-click.
* 📢 **Radio Commercials & Sponsor Jingle Engine:** Broadcast sponsor audio ads or built-in synthesized FM radio chimes to all vehicle radios, accompanied by animated sponsor HUD cards. Paused music automatically resumes from the exact second when ads finish.
* 🎙️ **Microphone Ducking & Talkover:** Background music volume automatically drops by 75% when the DJ speaks into the studio mic and smoothly fades back when they finish speaking.
* ⚡ **8-Pad Soundboard & Jingle Box:** Airhorn, Scratch, Cheers, Bass Drop, FM Jingle, Whoosh, Buzzer, Drumroll—broadcasted in real-time to all frequency listeners.
* 🚗 **True Vehicle-Only Immersion:** Tuned frequencies play through vehicle speakers. Stepping out of a vehicle or switching native GTA radio channels instantly cuts off audio without cluttering spatial voice chat.
* 🔇 **Zero Voice Bleeding (`callMuted`):** Listeners enjoy radio stations in vehicles with standard 3D spatial proximity voice (talking to passengers) and walkie-talkies (`mm_radio`) 100% operational, without leaking their microphones into the public radio broadcast.
* 🖼️ **Dynamic Custom Station Logo:** Customize station logos on the fly—reflects live across the DJ mixer console and listeners' on-screen track HUD toasts.

---

## 🚀 Installation

1. **Clone or Download** this repository into your FiveM server's resources directory:
   ```bash
   cd resources/[NS]
   git clone https://github.com/d3xllive/qbx_radiostation.git
   ```

2. **Add to `server.cfg`:**
   ```cfg
   ensure qbx_radiostation
   ```

3. **Database Setup:**
   * `qbx_radiostation` automatically creates all required database tables (`radio_stations`, `radio_hosts`, `radio_playlists`, `radio_ads`) on first startup.

4. **Configuration (`config.lua`):**
   * Select your voice system: `'pma-voice-call'` *(Recommended - guarantees zero interference with `mm_radio` / walkie-talkies)*, `'pma-voice-radio'`, `'saltychat'`, or `'mumble-voip'`.

---

## 💻 Commands & Controls

| Command | Description | Permission |
|---|---|---|
| `/djpanel` | Opens the Studio DJ Mixing Console | Station Owner & Co-Hosts |
| `/istek [YouTube Link] [Message]` | Sends a song request and on-air shoutout | All Listeners in Vehicle |
| `/radyokur [Name] [Frequency]` | Registers a new custom radio station | Players |
| `/radyoayarla [Frequency]` | Tunes vehicle radio to custom frequency | In Vehicle |
| `/radyodurdur` | Turns off vehicle radio station | In Vehicle |
| `/radyoyayin` | Toggles on-air microphone broadcast | Station Owner & Co-Hosts |
| `/radyolistesi` | Lists all active radio stations | All Players |
| `/radyohostekle [Player ID]` | Grants co-host permissions to a player | Station Owner |
| `/radyohostcikar [Player ID]` | Revokes co-host permissions | Station Owner |
| `/radyohostlar` | Lists registered co-hosts | Station Owner |

---

## 🎛️ DJ Studio Console Guide

```
┌────────────────────────────────────────────────────────────────────────┐
│  [📻 STÜDYO & MÜZİK] [💌 İSTEKLER] [📞 CANLI KONUK] [📁 LİSTELER] ...   │
├────────────────────────────────────────────────────────────────────────┤
│  1. Paste YouTube URL / Song Title & click [▶ Çal] or [➕ Sıraya At]     │
│  2. Toggle Studio Mic or hold [BAS-KONUŞ] to speak live (No GTA key)   │
│  3. Trigger real-time Soundboard jingles (Airhorn, Scratch, Bass Drop) │
│  4. Manage custom playlists, approve listener song requests & run ads  │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 📂 Project Architecture

```
qbx_radiostation/
├── client/
│   ├── main.lua            # NUI bridge, net events & command handlers
│   ├── vehicle_radio.lua   # 250ms vehicle & GTA wheel radio watcher
│   └── voice_bridge.lua    # pma-voice / SaltyChat zero-bleed voice router
├── server/
│   └── main.lua            # Database migrations, sync hub, playlists & ads
├── web/
│   ├── css/
│   │   └── style.css       # #151515 & #36FF9F Design System
│   ├── js/
│   │   └── app.js          # Synchronized audio player & NUI controllers
│   └── index.html          # 6-Tab Studio Master UI
├── config.lua              # Voice system, frequency limits & volume settings
├── fxmanifest.lua          # Resource manifest & metadata
└── README.md               # Documentation
```

---

<div align="center">
  <p>Crafted with ❤️ by <strong>D3XL & NexuS Studio</strong></p>
  <p>⭐ Don't forget to star the repository if you enjoy using this resource!</p>
</div>
