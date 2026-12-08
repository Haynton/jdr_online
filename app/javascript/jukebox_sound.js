// The music the game master plays to the table (« Jukebox », JukeboxPlayer), at the same moment on every page: each
// page works out where the track is from when it started on the server. Through Web Audio, which alone sets the volume
// on an iPhone and fades in and out. The volume is each player's, kept in this browser (game_rooms/settings/_music_volume)
const MUSIC_VOLUME_KEY = "game_room_music_volume"
const DEFAULT_VOLUME = 60
const FADE_SECONDS = 0.5
// Closer than this, a page that plays keeps going rather than jump in the music
const ALLOWED_DRIFT_SECONDS = 2
// The time a browser takes to wake its sound up, when the page may play
const WAKE_MILLISECONDS = 300

let player = null
let shownState = null
let latestRequest = 0
// How far the clock of the server is ahead of this device. A message is read a little after the server wrote it, an
// old one caught up after a lost connection long after: the largest gap seen is the closest to the truth
let serverClockAhead = -Infinity

export const readMusicVolume = () => {
  try {
    const stored = localStorage.getItem(MUSIC_VOLUME_KEY)
    return stored === null ? DEFAULT_VOLUME : Number(stored)
  } catch {
    return DEFAULT_VOLUME
  }
}

const fadeTo = ({ context, gain }, level, seconds = FADE_SECONDS) => {
  const now = context.currentTime
  gain.gain.cancelScheduledValues(now)
  gain.gain.setValueAtTime(gain.gain.value, now)
  gain.gain.linearRampToValueAtTime(level, now + seconds)
}

export const writeMusicVolume = (percent) => {
  try {
    localStorage.setItem(MUSIC_VOLUME_KEY, percent)
  } catch {
    // Storage blocked (private window): the volume holds until the page is left
  }
  if (player && !player.audio.paused) fadeTo(player, percent / 100, 0.1)
}

export const noteServerTime = (serverNow) => {
  serverClockAhead = Math.max(serverClockAhead, Date.parse(serverNow) - Date.now())
}

const serverTime = () => Date.now() + serverClockAhead

// Where the track is, in seconds; null once a track that does not loop has ended
const trackPosition = ({ started_at: startedAt, paused_at: pausedAt, loop }, duration) => {
  const until = pausedAt ? Date.parse(pausedAt) : serverTime()
  const elapsed = Math.max(0, (until - Date.parse(startedAt)) / 1000)
  if (loop) return elapsed % duration
  return elapsed < duration ? elapsed : null
}

const musicPlayer = () => {
  if (player) return player

  const audio = new Audio()
  const context = new AudioContext()
  const gain = context.createGain()
  gain.gain.value = 0
  context.createMediaElementSource(audio).connect(gain).connect(context.destination)
  player = { audio, context, gain }
  return player
}

// The whole file first, then played from the memory of the page: a server that cannot send part of a file (Sprockets,
// in development) would leave the music unable to start in the middle
const loadTrack = async (currentPlayer, url) => {
  if (currentPlayer.trackUrl === url) return

  const response = await fetch(url)
  if (!response.ok) throw new Error(response.statusText)
  const file = await response.blob()
  if (currentPlayer.audio.src.startsWith("blob:")) URL.revokeObjectURL(currentPlayer.audio.src)
  await new Promise((resolve, reject) => {
    currentPlayer.audio.addEventListener("loadedmetadata", resolve, { once: true })
    currentPlayer.audio.addEventListener("error", reject, { once: true })
    currentPlayer.audio.src = URL.createObjectURL(file)
  })
  currentPlayer.trackUrl = url
}

// A browser plays a sound only once the page has been touched: until then, the button « Activer la musique ». A track
// that already plays may still be silent, the sound of the page asleep: it is woken up the same way
const soundAllowed = async ({ audio, context }) => {
  if (!audio.paused && context.state === "running") return true

  try {
    await audio.play()
  } catch {
    return false
  }
  context.resume().catch(() => {})
  await new Promise((resolve) => { setTimeout(resolve, WAKE_MILLISECONDS) })
  return context.state === "running"
}

// While the music plays, the volume always heads for the one chosen: from silence, or from a fade left halfway
const playFrom = async (request, position) => {
  const { audio } = player
  if (audio.paused || Math.abs(audio.currentTime - position) > ALLOWED_DRIFT_SECONDS) audio.currentTime = position
  const allowed = await soundAllowed(player)
  if (allowed && request === latestRequest) fadeTo(player, readMusicVolume() / 100)
  return allowed
}

// After the fade, unless the game master changed the music meanwhile
const fadeOutThen = (request, finish) => {
  fadeTo(player, 0)
  setTimeout(() => { if (request === latestRequest) finish() }, FADE_SECONDS * 1000)
}

export const stopMusic = () => {
  latestRequest += 1
  if (!player || player.audio.paused) return

  fadeOutThen(latestRequest, () => player.audio.pause())
}

// state: what the page holds (jukebox_page_state). Answers whether the page is heard, false while the browser keeps it
// silent
export const playMusic = async (state) => {
  shownState = state.url ? state : null
  if (!state.url) {
    stopMusic()
    return true
  }
  latestRequest += 1
  const request = latestRequest
  const currentPlayer = musicPlayer()
  await loadTrack(currentPlayer, state.url)
  if (request !== latestRequest) return true

  const { audio } = currentPlayer
  audio.loop = state.loop
  const position = trackPosition(state, audio.duration)
  if (position === null) return true
  if (!state.paused_at) return playFrom(request, position)

  fadeOutThen(request, () => {
    audio.pause()
    audio.currentTime = position
  })
  return true
}

// Where the music of the table is and how long its track lasts, in seconds, for the timer of « En cours »
export const musicTime = () => {
  const duration = player?.audio.duration
  if (!shownState || !duration) return null

  return { elapsed: trackPosition(shownState, duration) ?? duration, duration }
}

// The touch the browser waits for: called by the click on « Activer la musique », before anything is awaited
export const wakeMusic = () => {
  if (!player) return

  player.context.resume().catch(() => {})
  player.audio.play().catch(() => {})
}
