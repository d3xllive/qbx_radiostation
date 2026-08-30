/* ==========================================================================
   QBox Radio Studio - TGIANN Styled Audio & Synchronized Broadcast Engine
   ========================================================================== */

let isPanelOpen = false;
let isBroadcasting = false;
let isStudioMicOn = false;
let currentFrequency = null;
let masterVolume = 80;
let isDucked = false;

let currentTrack = {
    url: null,
    title: 'Henüz Parça Seçilmedi',
    duration: 0,
    startedAt: 0,
    offset: 0,
    isPlaying: false
};

let queueList = [];
let songRequests = [];
let stationPlaylists = [];
let stationAds = [];
let activeGuest = null;
let stationHosts = [];
let stationInfo = { name: 'LOS SANTOS RADIO', frequency: 104.5, owner: 'Bilinmiyor', isLive: false, logo: '' };

// Web Audio API Synthesizer
let audioCtx = null;

// HTML5 & YouTube Elements
let ytPlayer = null;
let isYtReady = false;
let ytPendingPlay = null;
const html5Audio = document.getElementById('html5-audio');
if (html5Audio) {
    html5Audio.addEventListener('ended', () => {
        updateVisualizerState(false);
        postNui('trackFinished', { frequency: currentFrequency });
    });
}

// UI DOM Elements
const djPanel = document.getElementById('dj-panel');
const songHud = document.getElementById('song-hud');
const hudStationName = document.getElementById('hud-station-name');
const hudSongTitle = document.getElementById('hud-song-title');
const hudDefaultIcon = document.getElementById('hud-default-icon');
const hudCustomLogo = document.getElementById('hud-custom-logo');

const panelStationName = document.getElementById('panel-station-name');
const panelStationFreqSub = document.getElementById('panel-station-freq-sub');
const panelStationLogoImg = document.getElementById('panel-station-logo-img');
const onAirBadge = document.getElementById('on-air-badge');
const panelListenerCount = document.getElementById('panel-listener-count');
const btnClosePanel = document.getElementById('btn-close-panel');

// Tab Buttons & Panels
const tabButtons = document.querySelectorAll('.tg-tab-btn');
const tabContents = document.querySelectorAll('.tg-tab-content');
const badgeRequestsCount = document.getElementById('badge-requests-count');
const dotGuestActive = document.getElementById('dot-guest-active');

// Now Playing Elements
const currentTrackTitle = document.getElementById('current-track-title');
const currentTrackArtist = document.getElementById('current-track-artist');
const vinylDisc = document.getElementById('vinyl-disc');
const trackCurrentTime = document.getElementById('track-current-time');
const trackDuration = document.getElementById('track-duration');
const progressBarFill = document.getElementById('progress-bar-fill');
const progressBarContainer = document.getElementById('progress-bar-container');

const btnPlayPause = document.getElementById('btn-play-pause');
const playPauseIcon = document.getElementById('play-pause-icon');
const btnStopTrack = document.getElementById('btn-stop-track');
const btnNextTrack = document.getElementById('btn-next-track');

// Queue Elements
const trackUrlInput = document.getElementById('track-url-input');
const btnPlayNow = document.getElementById('btn-play-now');
const btnAddQueue = document.getElementById('btn-add-queue');
const queueListContainer = document.getElementById('queue-list-container');
const queueCount = document.getElementById('queue-count');
const btnClearQueue = document.getElementById('btn-clear-queue');

// Mix & Mic Elements
const musicVolSlider = document.getElementById('music-vol-slider');
const musicVolVal = document.getElementById('music-vol-val');
const btnToggleBroadcast = document.getElementById('btn-toggle-broadcast');
const broadcastBtnText = document.getElementById('broadcast-btn-text');
const btnStudioMicToggle = document.getElementById('btn-studio-mic-toggle');
const studioMicIcon = document.getElementById('studio-mic-icon');
const studioMicTitle = document.getElementById('studio-mic-title');
const btnStudioMicPtt = document.getElementById('btn-studio-mic-ptt');
const vuMeterBox = document.getElementById('vu-meter-box');

// Co-Host Elements
const hostPlayerId = document.getElementById('host-player-id');
const btnAddHost = document.getElementById('btn-add-host');
const hostsListContainer = document.getElementById('hosts-list-container');
const stationOwnerName = document.getElementById('station-owner-name');

// Requests Elements
const requestsListContainer = document.getElementById('requests-list-container');
const btnClearAllRequests = document.getElementById('btn-clear-all-requests');

// Guest Elements
const guestPlayerId = document.getElementById('guest-player-id');
const btnConnectGuest = document.getElementById('btn-connect-guest');
const guestOfflineView = document.getElementById('guest-offline-view');
const guestOnlineView = document.getElementById('guest-online-view');
const guestPlayerName = document.getElementById('guest-player-name');
const btnDisconnectGuest = document.getElementById('btn-disconnect-guest');

// Playlists Elements
const playlistsListContainer = document.getElementById('playlists-list-container');
const inputPlaylistName = document.getElementById('input-playlist-name');
const btnCreatePlaylist = document.getElementById('btn-create-playlist');
const selectedPlaylistTitle = document.getElementById('selected-playlist-title');
const btnLoadSelectedPlaylist = document.getElementById('btn-load-selected-playlist');
const playlistAddTrackBox = document.getElementById('playlist-add-track-box');
const inputPlTrackTitle = document.getElementById('input-pl-track-title');
const inputPlTrackUrl = document.getElementById('input-pl-track-url');
const btnAddTrackToPlaylist = document.getElementById('btn-add-track-to-playlist');
const playlistTracksContainer = document.getElementById('playlist-tracks-container');
let selectedPlaylistId = null;

// Ads Elements
const adsListContainer = document.getElementById('ads-list-container');
const inputAdSponsor = document.getElementById('input-ad-sponsor');
const inputAdTagline = document.getElementById('input-ad-tagline');
const inputAdUrl = document.getElementById('input-ad-url');
const btnCreateAd = document.getElementById('btn-create-ad');

// Logo Customizer Elements
const inputStationLogoUrl = document.getElementById('input-station-logo-url');
const btnSaveStationLogo = document.getElementById('btn-save-station-logo');
const previewLogoImg = document.getElementById('preview-logo-img');

// ==================== YOUTUBE IFRAME API ====================
function initYouTubePlayer() {
    if (ytPlayer && ytPlayer.loadVideoById) return;
    if (window.YT && window.YT.Player) {
        try {
            ytPlayer = new YT.Player('yt-player', {
                height: '100',
                width: '100',
                playerVars: {
                    'autoplay': 1,
                    'controls': 0,
                    'disablekb': 1,
                    'fs': 0,
                    'rel': 0,
                    'enablejsapi': 1
                },
                events: {
                    'onReady': onPlayerReady,
                    'onStateChange': onPlayerStateChange,
                    'onError': onPlayerError
                }
            });
        } catch (e) {
            console.error('[qbx_radiostation] YT Player Init Error:', e);
        }
    }
}

window.onYouTubeIframeAPIReady = function() {
    initYouTubePlayer();
};

if (window.YT && window.YT.Player) {
    initYouTubePlayer();
}

function onPlayerReady(event) {
    isYtReady = true;
    if (ytPendingPlay) {
        startYouTubeTrack(ytPendingPlay.id, ytPendingPlay.offset, ytPendingPlay.volume);
        ytPendingPlay = null;
    }
}

function onPlayerStateChange(event) {
    if (event.data === YT.PlayerState.PLAYING) {
        updateVisualizerState(true);
        if (ytPlayer && ytPlayer.getDuration) {
            const dur = ytPlayer.getDuration();
            if (dur && dur > 0) {
                currentTrack.duration = dur;
                trackDuration.textContent = formatTime(dur);
            }
        }
    } else if (event.data === YT.PlayerState.ENDED) {
        updateVisualizerState(false);
        postNui('trackFinished', { frequency: currentFrequency });
    } else if (event.data === YT.PlayerState.PAUSED) {
        updateVisualizerState(false);
    }
}

function onPlayerError(event) {
    console.warn('[qbx_radiostation] YouTube Oynatma Hatasi:', event.data);
    updateVisualizerState(false);
}

// ==================== AUDIO / STREAM PLAYBACK ====================
function extractYouTubeId(url) {
    if (!url || typeof url !== 'string') return null;
    const clean = url.trim();

    // 1. Direct ID (11 characters without slashes or dots)
    if (clean.length === 11 && !clean.includes('/') && !clean.includes('.') && !clean.includes('?') && !clean.includes('&')) {
        return clean;
    }

    // 2. youtu.be/ID
    const youtuBe = clean.match(/youtu\.be\/([a-zA-Z0-9_-]{11})/);
    if (youtuBe && youtuBe[1]) return youtuBe[1];

    // 3. youtube.com/watch?v=ID or music.youtube.com/watch?v=ID
    const ytWatch = clean.match(/[?&]v=([a-zA-Z0-9_-]{11})/);
    if (ytWatch && ytWatch[1]) return ytWatch[1];

    // 4. youtube.com/embed/ID or youtube.com/v/ID or youtube.com/shorts/ID
    const ytEmbed = clean.match(/(?:embed|v|shorts)\/([a-zA-Z0-9_-]{11})/);
    if (ytEmbed && ytEmbed[1]) return ytEmbed[1];

    // 5. Generic regex fallback
    const match = clean.match(/(?:https?:\/\/)?(?:www\.|m\.|music\.)?(?:youtube\.com|youtu\.be)\/(?:watch\?v=|embed\/|v\/|shorts\/|user\/\S+|)?([a-zA-Z0-9_-]{11})/);
    return (match && match[1]) ? match[1] : null;
}

function startAudioPlayback(url, title, offset, volume) {
    if (!url) return;
    currentTrack.url = url;
    currentTrack.title = title || 'Canlı Müzik Yayını';
    currentTrack.offset = offset || 0;
    currentTrack.isPlaying = true;

    currentTrackTitle.textContent = currentTrack.title;
    currentTrackArtist.textContent = 'Canlı Yayın Akışı';

    const effectiveVol = isDucked ? (volume * 0.25) : volume;

    const ytId = extractYouTubeId(url);
    if (ytId) {
        if (html5Audio) {
            html5Audio.pause();
            html5Audio.src = '';
        }
        if (isYtReady && ytPlayer && ytPlayer.loadVideoById) {
            startYouTubeTrack(ytId, offset, effectiveVol);
        } else {
            ytPendingPlay = { id: ytId, offset: offset, volume: effectiveVol };
            initYouTubePlayer();
        }
    } else {
        if (ytPlayer && ytPlayer.stopVideo) {
            try { ytPlayer.stopVideo(); } catch (e) {}
        }
        if (html5Audio) {
            html5Audio.src = url;
            html5Audio.volume = effectiveVol / 100;
            html5Audio.currentTime = offset || 0;
            html5Audio.play().catch(e => console.warn('[qbx_radiostation] Audio Exception:', e));
        }
    }

    updateVisualizerState(true);
    showSongHudToast(stationInfo.name + ' • ' + (currentFrequency || stationInfo.frequency) + ' MHz', currentTrack.title, stationInfo.logo);
}

function startYouTubeTrack(videoId, offset, vol) {
    if (!ytPlayer || !ytPlayer.loadVideoById) {
        ytPendingPlay = { id: videoId, offset: offset, volume: vol };
        initYouTubePlayer();
        return;
    }
    try {
        ytPlayer.loadVideoById({
            videoId: videoId,
            startSeconds: Math.floor(offset || 0)
        });
        const v = (vol !== undefined) ? vol : (isDucked ? masterVolume * 0.25 : masterVolume);
        ytPlayer.setVolume(v);
        ytPlayer.unMute();
        ytPlayer.playVideo();
    } catch (e) {
        console.error('[qbx_radiostation] Error playing YT video:', e);
    }
}

function stopAudioPlayback() {
    currentTrack.isPlaying = false;
    currentTrack.url = null;
    currentTrack.title = 'Henüz Parça Seçilmedi';
    currentTrack.duration = 0;
    currentTrack.offset = 0;

    if (ytPlayer && ytPlayer.stopVideo) {
        try { ytPlayer.stopVideo(); } catch (e) {}
    }
    if (html5Audio) {
        html5Audio.pause();
        html5Audio.src = '';
    }

    currentTrackTitle.textContent = 'Henüz Parça Seçilmedi';
    currentTrackArtist.textContent = 'Canlı Yayın Akışı';
    trackCurrentTime.textContent = '00:00';
    trackDuration.textContent = '00:00';
    progressBarFill.style.width = '0%';

    updateVisualizerState(false);
}

function setPlaybackVolume(vol) {
    masterVolume = vol;
    const effective = isDucked ? (masterVolume * 0.25) : masterVolume;
    if (ytPlayer && ytPlayer.setVolume) {
        try { ytPlayer.setVolume(effective); } catch (e) {}
    }
    if (html5Audio) {
        html5Audio.volume = effective / 100;
    }
}

function applyDucking(ducked) {
    isDucked = ducked;
    setPlaybackVolume(masterVolume);
}

function updateVisualizerState(playing) {
    if (playing) {
        vinylDisc.classList.add('spinning');
        playPauseIcon.className = 'fa-solid fa-pause';
    } else {
        vinylDisc.classList.remove('spinning');
        playPauseIcon.className = 'fa-solid fa-play';
    }
}

function formatTime(seconds) {
    if (!seconds || isNaN(seconds)) return '00:00';
    const m = Math.floor(seconds / 60);
    const s = Math.floor(seconds % 60);
    return `${m < 10 ? '0' : ''}${m}:${s < 10 ? '0' : ''}${s}`;
}

// Progress Bar Ticker
setInterval(() => {
    if (!currentTrack.isPlaying) return;

    let currentSec = 0;
    let totalSec = currentTrack.duration || 0;

    if (ytPlayer && ytPlayer.getCurrentTime && isYtReady) {
        try {
            currentSec = ytPlayer.getCurrentTime() || 0;
            const dur = ytPlayer.getDuration() || 0;
            if (dur > 0) totalSec = dur;
        } catch (e) {}
    } else if (html5Audio && !html5Audio.paused) {
        currentSec = html5Audio.currentTime || 0;
        if (html5Audio.duration > 0) totalSec = html5Audio.duration;
    }

    trackCurrentTime.textContent = formatTime(currentSec);
    trackDuration.textContent = formatTime(totalSec);

    if (totalSec > 0) {
        const pct = Math.min(100, Math.max(0, (currentSec / totalSec) * 100));
        progressBarFill.style.width = pct + '%';
    }
}, 500);

// ==================== HUD TOAST ====================
let hudTimeout = null;
function showSongHudToast(stationText, songTitle, logoUrl) {
    hudStationName.textContent = stationText;
    hudSongTitle.textContent = songTitle;

    if (logoUrl && logoUrl.trim() !== '') {
        hudCustomLogo.src = logoUrl;
        hudCustomLogo.classList.remove('hidden');
        hudDefaultIcon.classList.add('hidden');
    } else {
        hudCustomLogo.classList.add('hidden');
        hudDefaultIcon.classList.remove('hidden');
    }

    songHud.classList.remove('hidden');

    if (hudTimeout) clearTimeout(hudTimeout);
    hudTimeout = setTimeout(() => {
        songHud.classList.add('hidden');
    }, 5500);
}

// ==================== SOUNDBOARD AUDIO SYNTHESIZER ====================
function getAudioContext() {
    if (!audioCtx) {
        const AudioContextClass = window.AudioContext || window.webkitAudioContext;
        audioCtx = new AudioContextClass();
    }
    if (audioCtx.state === 'suspended') {
        audioCtx.resume();
    }
    return audioCtx;
}

function playSynthesizedSfx(sfxType) {
    try {
        const ctx = getAudioContext();
        const now = ctx.currentTime;

        if (sfxType === 'airhorn') {
            const freqs = [466.16, 466.16, 466.16, 466.16, 622.25];
            const times = [0, 0.14, 0.28, 0.42, 0.60];
            times.forEach((t, i) => {
                const osc = ctx.createOscillator();
                const gain = ctx.createGain();
                osc.type = 'sawtooth';
                osc.frequency.setValueAtTime(freqs[i] || 466.16, now + t);
                gain.gain.setValueAtTime(0.3, now + t);
                gain.gain.exponentialRampToValueAtTime(0.01, now + t + 0.12);
                osc.connect(gain);
                gain.connect(ctx.destination);
                osc.start(now + t);
                osc.stop(now + t + 0.14);
            });

        } else if (sfxType === 'scratch') {
            const osc = ctx.createOscillator();
            const gain = ctx.createGain();
            osc.type = 'sawtooth';
            osc.frequency.setValueAtTime(200, now);
            osc.frequency.linearRampToValueAtTime(1200, now + 0.08);
            osc.frequency.linearRampToValueAtTime(300, now + 0.16);
            osc.frequency.linearRampToValueAtTime(900, now + 0.24);
            gain.gain.setValueAtTime(0.3, now);
            gain.gain.exponentialRampToValueAtTime(0.01, now + 0.3);
            osc.connect(gain);
            gain.connect(ctx.destination);
            osc.start(now);
            osc.stop(now + 0.32);

        } else if (sfxType === 'bassdrop') {
            const osc = ctx.createOscillator();
            const gain = ctx.createGain();
            osc.type = 'sine';
            osc.frequency.setValueAtTime(180, now);
            osc.frequency.exponentialRampToValueAtTime(35, now + 1.2);
            gain.gain.setValueAtTime(0.5, now);
            gain.gain.exponentialRampToValueAtTime(0.01, now + 1.2);
            osc.connect(gain);
            gain.connect(ctx.destination);
            osc.start(now);
            osc.stop(now + 1.25);

        } else if (sfxType === 'whoosh') {
            const bufferSize = ctx.sampleRate * 0.5;
            const buffer = ctx.createBuffer(1, bufferSize, ctx.sampleRate);
            const data = buffer.getChannelData(0);
            for (let i = 0; i < bufferSize; i++) data[i] = Math.random() * 2 - 1;
            const noise = ctx.createBufferSource();
            noise.buffer = buffer;
            const filter = ctx.createBiquadFilter();
            filter.type = 'bandpass';
            filter.frequency.setValueAtTime(300, now);
            filter.frequency.exponentialRampToValueAtTime(3500, now + 0.25);
            filter.frequency.exponentialRampToValueAtTime(400, now + 0.5);
            const gain = ctx.createGain();
            gain.gain.setValueAtTime(0.01, now);
            gain.gain.linearRampToValueAtTime(0.4, now + 0.25);
            gain.gain.linearRampToValueAtTime(0.01, now + 0.5);
            noise.connect(filter);
            filter.connect(gain);
            gain.connect(ctx.destination);
            noise.start(now);

        } else if (sfxType === 'radiojingle') {
            const notes = [523.25, 659.25, 783.99, 1046.50];
            notes.forEach((freq, i) => {
                const osc = ctx.createOscillator();
                const gain = ctx.createGain();
                osc.type = 'triangle';
                osc.frequency.setValueAtTime(freq, now + i * 0.12);
                gain.gain.setValueAtTime(0.25, now + i * 0.12);
                gain.gain.exponentialRampToValueAtTime(0.01, now + (i + 1) * 0.12 + 0.2);
                osc.connect(gain);
                gain.connect(ctx.destination);
                osc.start(now + i * 0.12);
                osc.stop(now + (i + 1) * 0.12 + 0.25);
            });

        } else if (sfxType === 'buzzer') {
            const osc = ctx.createOscillator();
            const gain = ctx.createGain();
            osc.type = 'sawtooth';
            osc.frequency.setValueAtTime(150, now);
            gain.gain.setValueAtTime(0.35, now);
            gain.gain.exponentialRampToValueAtTime(0.01, now + 0.5);
            osc.connect(gain);
            gain.connect(ctx.destination);
            osc.start(now);
            osc.stop(now + 0.52);

        } else if (sfxType === 'drumroll') {
            for (let i = 0; i < 10; i++) {
                const t = now + (i * 0.05);
                const osc = ctx.createOscillator();
                const gain = ctx.createGain();
                osc.type = 'triangle';
                osc.frequency.setValueAtTime(120 + i * 5, t);
                gain.gain.setValueAtTime(0.2 + (i * 0.02), t);
                gain.gain.exponentialRampToValueAtTime(0.01, t + 0.04);
                osc.connect(gain);
                gain.connect(ctx.destination);
                osc.start(t);
                osc.stop(t + 0.05);
            }

        } else if (sfxType === 'applause') {
            const bufferSize = ctx.sampleRate * 1.2;
            const buffer = ctx.createBuffer(1, bufferSize, ctx.sampleRate);
            const data = buffer.getChannelData(0);
            for (let i = 0; i < bufferSize; i++) data[i] = (Math.random() * 2 - 1) * (Math.sin(i * 0.05) > 0.3 ? 1 : 0.2);
            const noise = ctx.createBufferSource();
            noise.buffer = buffer;
            const filter = ctx.createBiquadFilter();
            filter.type = 'lowpass';
            filter.frequency.setValueAtTime(1200, now);
            const gain = ctx.createGain();
            gain.gain.setValueAtTime(0.01, now);
            gain.gain.linearRampToValueAtTime(0.35, now + 0.2);
            gain.gain.exponentialRampToValueAtTime(0.01, now + 1.2);
            noise.connect(filter);
            filter.connect(gain);
            gain.connect(ctx.destination);
            noise.start(now);
        }
    } catch (e) {}
}

// ==================== TABS SWITCHER ====================
tabButtons.forEach(btn => {
    btn.addEventListener('click', () => {
        const targetTab = btn.dataset.tab;
        
        tabButtons.forEach(b => b.classList.remove('active'));
        tabContents.forEach(c => c.classList.remove('active'));

        btn.classList.add('active');
        const pane = document.getElementById(targetTab);
        if (pane) pane.classList.add('active');
    });
});

// ==================== NUI EVENT RECEIVER ====================
window.addEventListener('message', function(event) {
    const item = event.data;
    if (!item || !item.action) return;

    switch (item.action) {
        case 'openPanel':
            openDjPanel(item.data);
            break;
        case 'closePanel':
            closeDjPanel();
            break;
        case 'syncAudio':
            startAudioPlayback(item.url, item.title, item.offset, item.volume || masterVolume);
            break;
        case 'stopAudio':
            stopAudioPlayback();
            break;
        case 'setVolume':
            setPlaybackVolume(item.volume);
            break;
        case 'setDucking':
            applyDucking(item.ducked);
            break;
        case 'playSfx':
            playSynthesizedSfx(item.sfx);
            break;
        case 'updateListeners':
            if (panelListenerCount) panelListenerCount.textContent = item.count || 0;
            break;
        case 'updateStationInfo':
            updateStationMeta(item.data);
            break;
        case 'updateQueue':
            renderQueue(item.queue || []);
            break;
        case 'updateRequests':
            renderRequests(item.requests || []);
            break;
        case 'updateGuest':
            renderGuest(item.guest);
            break;
        case 'updatePlaylists':
            renderPlaylists(item.playlists || []);
            break;
        case 'updateAds':
            renderAds(item.ads || []);
            break;
        case 'updateStationLogo':
            if (item.data && item.data.logo !== undefined) {
                updateLogoUi(item.data.logo);
            }
            break;
        case 'updateHosts':
            renderHosts(item.hosts || []);
            break;
        case 'showSongHud':
            showSongHudToast(item.station, item.title, item.logo);
            break;
    }
});

// ==================== PANEL METHODS ====================
function openDjPanel(data) {
    isPanelOpen = true;
    djPanel.classList.remove('hidden');

    if (data) {
        stationInfo = data.station || stationInfo;
        currentFrequency = stationInfo.frequency;
        isBroadcasting = !!stationInfo.isLive;

        updateStationMeta(stationInfo);
        renderQueue(data.queue || []);
        renderRequests(data.requests || []);
        renderGuest(data.guest || null);
        renderPlaylists(data.playlists || []);
        renderAds(data.ads || []);
        renderHosts(data.hosts || []);

        if (stationInfo.logo) {
            updateLogoUi(stationInfo.logo);
            inputStationLogoUrl.value = stationInfo.logo;
            previewLogoImg.src = stationInfo.logo;
        }

        if (data.currentTrack && data.currentTrack.isPlaying) {
            currentTrack = data.currentTrack;
            currentTrackTitle.textContent = currentTrack.title || 'Canlı Müzik';
            updateVisualizerState(true);
        }
        if (data.listeners !== undefined) {
            panelListenerCount.textContent = data.listeners;
        }
    }
}

function closeDjPanel() {
    isPanelOpen = false;
    djPanel.classList.add('hidden');
    postNui('closePanel');
}

function updateStationMeta(data) {
    if (!data) return;
    stationInfo = Object.assign(stationInfo, data);
    panelStationName.textContent = stationInfo.name || 'LOS SANTOS RADIO';
    panelStationFreqSub.textContent = `CONTROL THE MUSIC, BROADCAST AND JINGLES • ${stationInfo.frequency || '104.5'} MHz`;
    currentFrequency = stationInfo.frequency;

    if (stationOwnerName) {
        stationOwnerName.innerHTML = `<i class="fa-solid fa-crown text-yellow"></i> ${stationInfo.owner || 'İstasyon Sahibi'}`;
    }

    setBroadcastUiState(stationInfo.isLive);
}

function setBroadcastUiState(live) {
    isBroadcasting = live;
    if (live) {
        onAirBadge.className = 'tg-badge air-badge on-air';
        onAirBadge.querySelector('.air-text').textContent = 'ON AIR';
        btnToggleBroadcast.className = 'btn-tg-action btn-broadcast-live stop-live';
        broadcastBtnText.textContent = 'YAYINI DURDUR';
    } else {
        onAirBadge.className = 'tg-badge air-badge off-air';
        onAirBadge.querySelector('.air-text').textContent = 'OFF AIR';
        btnToggleBroadcast.className = 'btn-tg-action btn-broadcast-live go-live';
        broadcastBtnText.textContent = 'CANLI YAYINA GEÇ';
        setStudioMicState(false);
    }
}

function setStudioMicState(active) {
    isStudioMicOn = active;

    if (active) {
        btnStudioMicToggle.className = 'btn-tg-mic mic-on';
        studioMicIcon.className = 'fa-solid fa-microphone';
        studioMicTitle.textContent = 'MİKROFON AÇIK';
        vuMeterBox.classList.add('active');
    } else {
        btnStudioMicToggle.className = 'btn-tg-mic mic-off';
        studioMicIcon.className = 'fa-solid fa-microphone-slash';
        studioMicTitle.textContent = 'MİKROFON KAPALI';
        vuMeterBox.classList.remove('active');
    }

    postNui('setStudioMic', { active: active, frequency: currentFrequency });
}

// ==================== 1. İSTEKLER LİSTESİ ====================
function renderRequests(requests) {
    songRequests = requests || [];
    badgeRequestsCount.textContent = songRequests.length;

    if (songRequests.length === 0) {
        requestsListContainer.innerHTML = `
            <div class="tg-empty-state">
                <i class="fa-solid fa-inbox"></i>
                <p>Henüz bekleyen istek parça bulunmuyor</p>
            </div>
        `;
        return;
    }

    requestsListContainer.innerHTML = '';
    songRequests.forEach(req => {
        const card = document.createElement('div');
        card.className = 'tg-request-card';
        card.innerHTML = `
            <div class="request-body">
                <div class="request-header-row">
                    <span class="request-sender"><i class="fa-solid fa-user"></i> ${req.senderName} (ID: ${req.senderId})</span>
                    <span class="request-time">${new Date(req.timestamp * 1000).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}</span>
                </div>
                <div class="request-url-title"><i class="fa-solid fa-music text-mint"></i> ${req.url}</div>
                <div class="request-note">"${req.note}"</div>
            </div>
            <div class="request-actions">
                <button class="btn-tg-small btn-mint btn-req-queue" data-id="${req.id}" title="Kuyruğa Ekle">
                    <i class="fa-solid fa-plus"></i> Sıraya Al
                </button>
                <button class="btn-tg-small btn-dark btn-req-play" data-id="${req.id}" data-url="${req.url}" data-title="${req.title}" title="Hemen Çal">
                    <i class="fa-solid fa-play"></i> Çal
                </button>
                <button class="btn-tg-small btn-danger btn-req-reject" data-id="${req.id}" title="Reddet">
                    <i class="fa-solid fa-trash"></i>
                </button>
            </div>
        `;
        requestsListContainer.appendChild(card);
    });

    requestsListContainer.querySelectorAll('.btn-req-queue').forEach(btn => {
        btn.addEventListener('click', () => {
            postNui('acceptSongRequest', { requestId: btn.dataset.id, frequency: currentFrequency });
        });
    });

    requestsListContainer.querySelectorAll('.btn-req-play').forEach(btn => {
        btn.addEventListener('click', () => {
            postNui('playTrackNow', { url: btn.dataset.url, title: btn.dataset.title, frequency: currentFrequency });
            postNui('acceptSongRequest', { requestId: btn.dataset.id, frequency: currentFrequency });
        });
    });

    requestsListContainer.querySelectorAll('.btn-req-reject').forEach(btn => {
        btn.addEventListener('click', () => {
            postNui('rejectSongRequest', { requestId: btn.dataset.id, frequency: currentFrequency });
        });
    });
}

// ==================== 2. CANLI KONUK LİSTESİ ====================
function renderGuest(guest) {
    activeGuest = guest;

    if (guest && guest.id) {
        guestOfflineView.classList.add('hidden');
        guestOnlineView.classList.remove('hidden');
        dotGuestActive.classList.remove('hidden');
        guestPlayerName.textContent = `${guest.name} (ID: ${guest.id})`;
    } else {
        guestOfflineView.classList.remove('hidden');
        guestOnlineView.classList.add('hidden');
        dotGuestActive.classList.add('hidden');
    }
}

// ==================== 4. ÇALMA LİSTELERİ YÖNETİCİSİ ====================
function renderPlaylists(playlists) {
    stationPlaylists = playlists || [];

    playlistsListContainer.innerHTML = '';
    if (stationPlaylists.length === 0) {
        playlistsListContainer.innerHTML = `
            <div class="tg-empty-state">
                <i class="fa-solid fa-folder-open"></i>
                <p>Henüz bir çalma listesi oluşturmadınız. Yukarıdan yeni bir liste oluşturabilirsiniz.</p>
            </div>
        `;
        selectedPlaylistId = null;
        renderSelectedPlaylistTracks(null);
        return;
    }

    stationPlaylists.forEach(pl => {
        const card = document.createElement('div');
        const isActive = (selectedPlaylistId === pl.id);
        card.className = `pl-card ${isActive ? 'active' : ''}`;
        card.dataset.id = pl.id;
        card.innerHTML = `
            <div class="pl-card-info">
                <span class="pl-card-title"><i class="fa-solid fa-folder text-yellow"></i> ${pl.name}</span>
                <span class="pl-card-count">${pl.count || (pl.tracks ? pl.tracks.length : 0)} Parça</span>
            </div>
            <div class="pl-card-actions">
                <button class="btn-q-action play btn-load-pl" data-id="${pl.id}" title="Tümünü Sıraya Yükle">
                    <i class="fa-solid fa-play"></i>
                </button>
                <button class="btn-q-action delete btn-delete-pl" data-id="${pl.id}" title="Listeyi Sil">
                    <i class="fa-solid fa-trash"></i>
                </button>
            </div>
        `;

        card.addEventListener('click', (e) => {
            if (e.target.closest('.btn-load-pl') || e.target.closest('.btn-delete-pl')) return;
            selectedPlaylistId = pl.id;
            document.querySelectorAll('.pl-card').forEach(c => c.classList.remove('active'));
            card.classList.add('active');
            renderSelectedPlaylistTracks(pl);
        });

        playlistsListContainer.appendChild(card);
    });

    playlistsListContainer.querySelectorAll('.btn-load-pl').forEach(btn => {
        btn.addEventListener('click', (e) => {
            e.stopPropagation();
            const plId = parseInt(btn.dataset.id);
            postNui('loadPlaylistToQueue', { playlistId: plId, frequency: currentFrequency });
        });
    });

    playlistsListContainer.querySelectorAll('.btn-delete-pl').forEach(btn => {
        btn.addEventListener('click', (e) => {
            e.stopPropagation();
            const plId = parseInt(btn.dataset.id);
            if (selectedPlaylistId === plId) selectedPlaylistId = null;
            postNui('deletePlaylist', { playlistId: plId, frequency: currentFrequency });
        });
    });

    if (selectedPlaylistId) {
        const found = stationPlaylists.find(p => p.id === selectedPlaylistId);
        if (found) {
            renderSelectedPlaylistTracks(found);
        } else {
            selectedPlaylistId = null;
            renderSelectedPlaylistTracks(null);
        }
    }
}

function renderSelectedPlaylistTracks(pl) {
    if (!pl) {
        selectedPlaylistTitle.innerHTML = `<i class="fa-solid fa-music text-dim"></i> Liste İçeriği (Bir liste seçin)`;
        btnLoadSelectedPlaylist.classList.add('hidden');
        playlistAddTrackBox.classList.add('hidden');
        playlistTracksContainer.innerHTML = `
            <div class="tg-empty-state">
                <i class="fa-solid fa-hand-pointer"></i>
                <p>Soldaki listelerden birine tıklayarak şarkılarını görüntüleyin ve yönetin.</p>
            </div>
        `;
        return;
    }

    selectedPlaylistTitle.innerHTML = `<i class="fa-solid fa-folder-open text-yellow"></i> ${pl.name} (${pl.tracks ? pl.tracks.length : 0} Parça)`;
    btnLoadSelectedPlaylist.classList.remove('hidden');
    playlistAddTrackBox.classList.remove('hidden');

    btnLoadSelectedPlaylist.onclick = () => {
        postNui('loadPlaylistToQueue', { playlistId: pl.id, frequency: currentFrequency });
    };

    const tracks = pl.tracks || [];
    if (tracks.length === 0) {
        playlistTracksContainer.innerHTML = `
            <div class="tg-empty-state">
                <i class="fa-solid fa-music"></i>
                <p>Bu listede henüz şarkı bulunmuyor. Yukarıdaki formdan şarkı ekleyebilirsiniz.</p>
            </div>
        `;
        return;
    }

    playlistTracksContainer.innerHTML = '';
    tracks.forEach((t, idx) => {
        const row = document.createElement('div');
        row.className = 'pl-track-item';
        row.innerHTML = `
            <div class="pl-track-info">
                <span class="queue-index">#${idx + 1}</span>
                <span class="pl-track-title" title="${t.url}">${t.title || t.url}</span>
            </div>
            <div class="queue-item-actions">
                <button class="btn-q-action play btn-play-single-track" data-url="${t.url}" data-title="${t.title}" title="Şimdi Çal">
                    <i class="fa-solid fa-play"></i>
                </button>
                <button class="btn-q-action delete btn-remove-track-from-pl" data-plid="${pl.id}" data-idx="${idx}" title="Listeden Kaldır">
                    <i class="fa-solid fa-trash"></i>
                </button>
            </div>
        `;
        playlistTracksContainer.appendChild(row);
    });

    playlistTracksContainer.querySelectorAll('.btn-play-single-track').forEach(btn => {
        btn.addEventListener('click', () => {
            postNui('playTrackNow', { url: btn.dataset.url, title: btn.dataset.title, frequency: currentFrequency });
        });
    });

    playlistTracksContainer.querySelectorAll('.btn-remove-track-from-pl').forEach(btn => {
        btn.addEventListener('click', () => {
            const plId = parseInt(btn.dataset.plid);
            const idx = parseInt(btn.dataset.idx);
            postNui('removeTrackFromPlaylist', { playlistId: plId, trackIndex: idx, frequency: currentFrequency });
        });
    });
}

if (btnCreatePlaylist) {
    btnCreatePlaylist.addEventListener('click', () => {
        const name = inputPlaylistName.value.trim();
        if (!name) return;
        postNui('createPlaylist', { name: name, tracks: [], frequency: currentFrequency });
        inputPlaylistName.value = '';
    });
}

if (btnAddTrackToPlaylist) {
    btnAddTrackToPlaylist.addEventListener('click', () => {
        if (!selectedPlaylistId) return;
        const title = inputPlTrackTitle.value.trim();
        const url = inputPlTrackUrl.value.trim();
        if (!url) return;
        postNui('addTrackToPlaylist', {
            playlistId: selectedPlaylistId,
            title: title || 'Müzik Parçası',
            url: url,
            frequency: currentFrequency
        });
        inputPlTrackTitle.value = '';
        inputPlTrackUrl.value = '';
    });
}

// ==================== 5. REKLAM KUŞAĞI ====================
function renderAds(ads) {
    stationAds = ads || [];

    if (stationAds.length === 0) {
        stationAds = [
            { id: 1, name: 'Benny\'s Modifiye', sponsor: 'Benny\'s Motorworks', tagline: 'Şehrin En İyi Mekanik Atölyesi', audio_url: '' },
            { id: 2, name: 'Bahama Mamas Kulüp', sponsor: 'Bahama Mamas West', tagline: 'Los Santos\'un Kalbinde Gece Hayatı', audio_url: '' },
            { id: 3, name: 'Diamond Casino', sponsor: 'The Diamond Casino & Resort', tagline: 'Lüksün, Eğlencenin ve Heyecanın Adresi', audio_url: '' },
            { id: 4, name: 'Burger Shot', sponsor: 'Burger Shot', tagline: 'Sıcak, Lezzetli ve Hızlı Hamburgerler', audio_url: '' },
            { id: 5, name: 'Los Santos Customs', sponsor: 'Los Santos Customs', tagline: 'Performans Parçaları & Özel Boya Kaplamaları', audio_url: '' }
        ];
    }

    adsListContainer.innerHTML = '';
    stationAds.forEach(ad => {
        const card = document.createElement('div');
        card.className = 'ad-card';
        card.innerHTML = `
            <div class="ad-card-left">
                <div class="ad-icon">
                    <i class="fa-solid fa-bullhorn"></i>
                </div>
                <div class="ad-info">
                    <h3>${ad.sponsor}</h3>
                    <p>${ad.tagline}</p>
                </div>
            </div>
            <button class="btn-tg-small btn-mint btn-play-ad" data-id="${ad.id}">
                <i class="fa-solid fa-tower-broadcast"></i> Yayına Ver
            </button>
        `;
        adsListContainer.appendChild(card);
    });

    adsListContainer.querySelectorAll('.btn-play-ad').forEach(btn => {
        btn.addEventListener('click', () => {
            const adId = parseInt(btn.dataset.id);
            const found = stationAds.find(a => a.id === adId);
            if (found) {
                postNui('playRadioAd', {
                    adId: adId,
                    sponsor: found.sponsor,
                    tagline: found.tagline,
                    url: found.audio_url || '',
                    frequency: currentFrequency
                });
            }
        });
    });
}

if (btnCreateAd) {
    btnCreateAd.addEventListener('click', () => {
        const sponsor = inputAdSponsor.value.trim();
        const tagline = inputAdTagline.value.trim();
        const url = inputAdUrl.value.trim();
        if (!sponsor) return;
        postNui('createRadioAd', { sponsor: sponsor, tagline: tagline, url: url, frequency: currentFrequency });
        inputAdSponsor.value = '';
        inputAdTagline.value = '';
        inputAdUrl.value = '';
    });
}

// ==================== 6. LOGO CUSTOMIZER ====================
function updateLogoUi(logoUrl) {
    stationInfo.logo = logoUrl;
    if (logoUrl && logoUrl.trim() !== '') {
        panelStationLogoImg.src = logoUrl;
        panelStationLogoImg.classList.remove('hidden');
        hudCustomLogo.src = logoUrl;
        hudCustomLogo.classList.remove('hidden');
        hudDefaultIcon.classList.add('hidden');
    } else {
        panelStationLogoImg.classList.add('hidden');
        hudCustomLogo.classList.add('hidden');
        hudDefaultIcon.classList.remove('hidden');
    }
}

inputStationLogoUrl.addEventListener('input', (e) => {
    const url = e.target.value.trim();
    previewLogoImg.src = url || 'https://cdn-icons-png.flaticon.com/512/3075/3075908.png';
});

btnSaveStationLogo.addEventListener('click', () => {
    const url = inputStationLogoUrl.value.trim();
    updateLogoUi(url);
    postNui('updateStationLogo', { logoUrl: url, frequency: currentFrequency });
});

// ==================== RENDER QUEUE & HOSTS ====================
function renderQueue(queue) {
    queueList = queue || [];
    queueCount.textContent = queueList.length;

    if (queueList.length === 0) {
        queueListContainer.innerHTML = `
            <div class="tg-empty-queue">
                <i class="fa-solid fa-music"></i>
                <p>Kuyrukta parça bulunmuyor</p>
            </div>
        `;
        return;
    }

    queueListContainer.innerHTML = '';
    queueList.forEach((track, index) => {
        const item = document.createElement('div');
        item.className = 'queue-item';
        item.innerHTML = `
            <div class="queue-item-info">
                <span class="queue-index">#${index + 1}</span>
                <span class="queue-name" title="${track.title}">${track.title}</span>
            </div>
            <div class="queue-item-actions">
                <button class="btn-q-action play" data-index="${index}" title="Şimdi Çal">
                    <i class="fa-solid fa-play"></i>
                </button>
                <button class="btn-q-action delete" data-index="${index}" title="Sıradan Çıkar">
                    <i class="fa-solid fa-trash"></i>
                </button>
            </div>
        `;
        queueListContainer.appendChild(item);
    });

    queueListContainer.querySelectorAll('.btn-q-action.play').forEach(btn => {
        btn.addEventListener('click', () => {
            const idx = parseInt(btn.dataset.index);
            const tr = queueList[idx];
            if (tr) {
                postNui('playTrackNow', { url: tr.url, title: tr.title, frequency: currentFrequency });
                postNui('removeQueueTrack', { index: idx, frequency: currentFrequency });
            }
        });
    });

    queueListContainer.querySelectorAll('.btn-q-action.delete').forEach(btn => {
        btn.addEventListener('click', () => {
            const idx = parseInt(btn.dataset.index);
            postNui('removeQueueTrack', { index: idx, frequency: currentFrequency });
        });
    });
}

function renderHosts(hosts) {
    stationHosts = hosts || [];
    hostsListContainer.innerHTML = `
        <div class="tg-host-row">
            <span class="host-name" id="station-owner-name"><i class="fa-solid fa-crown text-yellow"></i> ${stationInfo.owner || 'İstasyon Sahibi'}</span>
            <span class="host-pill owner">Sahip</span>
        </div>
    `;

    stationHosts.forEach(host => {
        const item = document.createElement('div');
        item.className = 'tg-host-row';
        item.innerHTML = `
            <span class="host-name"><i class="fa-solid fa-user-tie"></i> ${host.name || host.citizenid}</span>
            <div style="display: flex; align-items: center; gap: 6px;">
                <span class="host-pill cohost">Co-Host</span>
                <button class="btn-q-action delete btn-remove-host" data-id="${host.id || host.citizenid}" title="Yetkiyi Al">
                    <i class="fa-solid fa-xmark"></i>
                </button>
            </div>
        `;
        hostsListContainer.appendChild(item);
    });

    hostsListContainer.querySelectorAll('.btn-remove-host').forEach(btn => {
        btn.addEventListener('click', () => {
            postNui('removeHost', { targetId: btn.dataset.id });
        });
    });
}

// ==================== EVENT LISTENERS ====================
document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && isPanelOpen) {
        closeDjPanel();
    }
});

btnClosePanel.addEventListener('click', closeDjPanel);

btnPlayNow.addEventListener('click', () => {
    const url = trackUrlInput.value.trim();
    if (!url) return;
    postNui('playTrackNow', { url: url, frequency: currentFrequency });
    trackUrlInput.value = '';
});

if (trackUrlInput) {
    trackUrlInput.addEventListener('keydown', (e) => {
        if (e.key === 'Enter') {
            const url = trackUrlInput.value.trim();
            if (!url) return;
            postNui('playTrackNow', { url: url, frequency: currentFrequency });
            trackUrlInput.value = '';
        }
    });
}

btnAddQueue.addEventListener('click', () => {
    const url = trackUrlInput.value.trim();
    if (!url) return;
    postNui('addTrackToQueue', { url: url, frequency: currentFrequency });
    trackUrlInput.value = '';
});

btnPlayPause.addEventListener('click', () => {
    if (currentTrack.isPlaying) {
        postNui('pauseTrack', { frequency: currentFrequency });
    } else {
        postNui('resumeTrack', { frequency: currentFrequency });
    }
});

btnStopTrack.addEventListener('click', () => {
    postNui('stopTrack', { frequency: currentFrequency });
});

btnNextTrack.addEventListener('click', () => {
    postNui('skipTrack', { frequency: currentFrequency });
});

btnClearQueue.addEventListener('click', () => {
    postNui('clearQueue', { frequency: currentFrequency });
});

btnClearAllRequests.addEventListener('click', () => {
    postNui('clearSongRequests', { frequency: currentFrequency });
});

btnConnectGuest.addEventListener('click', () => {
    const targetId = parseInt(guestPlayerId.value);
    if (!targetId) return;
    postNui('connectLiveGuest', { targetId: targetId, frequency: currentFrequency });
    guestPlayerId.value = '';
});

btnDisconnectGuest.addEventListener('click', () => {
    postNui('disconnectLiveGuest', { frequency: currentFrequency });
});

musicVolSlider.addEventListener('input', (e) => {
    const val = parseInt(e.target.value);
    musicVolVal.textContent = val + '%';
    setPlaybackVolume(val);
    postNui('setStationVolume', { volume: val, frequency: currentFrequency });
});

btnToggleBroadcast.addEventListener('click', () => {
    postNui('toggleBroadcast', { frequency: currentFrequency });
});

btnStudioMicToggle.addEventListener('click', () => {
    if (!isBroadcasting) {
        postNui('toggleBroadcast', { frequency: currentFrequency });
    }
    setStudioMicState(!isStudioMicOn);
});

btnStudioMicPtt.addEventListener('mousedown', () => {
    if (!isBroadcasting) {
        postNui('toggleBroadcast', { frequency: currentFrequency });
    }
    btnStudioMicPtt.classList.add('active');
    setStudioMicState(true);
});

btnStudioMicPtt.addEventListener('mouseup', () => {
    btnStudioMicPtt.classList.remove('active');
    setStudioMicState(false);
});

btnStudioMicPtt.addEventListener('mouseleave', () => {
    if (btnStudioMicPtt.classList.contains('active')) {
        btnStudioMicPtt.classList.remove('active');
        setStudioMicState(false);
    }
});

document.querySelectorAll('.tg-sfx-btn').forEach(btn => {
    btn.addEventListener('click', () => {
        const sfx = btn.dataset.sfx;
        playSynthesizedSfx(sfx);
        postNui('triggerSfx', { sfx: sfx, frequency: currentFrequency });
    });
});

btnAddHost.addEventListener('click', () => {
    const targetId = parseInt(hostPlayerId.value);
    if (!targetId) return;
    postNui('addHost', { targetId: targetId });
    hostPlayerId.value = '';
});

// NUI Callback Post Helper
function postNui(eventName, data) {
    fetch(`https://qbx_radiostation/${eventName}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data || {})
    }).catch(() => {});
}
