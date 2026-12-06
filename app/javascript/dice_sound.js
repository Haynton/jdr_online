// The sound of the dice of a roll (shared/_dice_roll_card): a real die thrown on a table, recorded by Anthony
// (app/assets/sounds/die_thrown_on_table.m4a, decision of 28 November, after several sounds made by the browser that never
// sounded right), played by the browser (Web Audio) when each die lands, each a little higher or lower, like real
// dice. Played only for who rolled, and only when they have not turned it off in the settings of the game
// (game_rooms/settings/_video, kept in this browser: localStorage, a convenience of each player). A browser plays a
// sound only once the page has been touched, and may put it to sleep again (Safari, when the call takes the sound or
// the tab is left): every touch or key wakes it up, ready for the next roll
export const DICE_SOUND_KEY = "game_room_dice_sound"
const TURNED_OFF = "off"
// Each die a little higher or lower than the recording, up to this share
const PITCH_SPREAD = 0.08

let audioContext = null
let output = null
const recordings = new Map()

export const diceSoundTurnedOn = () => {
  try {
    return localStorage.getItem(DICE_SOUND_KEY) !== TURNED_OFF
  } catch {
    return true
  }
}

export const turnDiceSound = (on) => {
  try {
    if (on) {
      localStorage.removeItem(DICE_SOUND_KEY)
    } else {
      localStorage.setItem(DICE_SOUND_KEY, TURNED_OFF)
    }
  } catch {
    // Storage blocked (private window): the sound stays as it is
  }
}

// Every die goes through a limiter on its way out, so that several dice landing together never crackle; slow enough to
// let the very start of the impact through
const soundOutput = (context) => {
  if (output) return output

  output = new DynamicsCompressorNode(context, { threshold: -4, knee: 4, ratio: 8, attack: 0.012, release: 0.15 })
  output.connect(context.destination)
  return output
}

const playRecording = (context, recording, startTime, loudness) => {
  const volume = context.createGain()
  volume.gain.value = loudness
  volume.connect(soundOutput(context))

  const sound = context.createBufferSource()
  sound.buffer = recording
  sound.playbackRate.value = 1 - PITCH_SPREAD + (Math.random() * PITCH_SPREAD * 2)
  sound.connect(volume)
  sound.start(startTime)
}

// Loaded once per page, then kept; a recording that could not be loaded (the network, a page left) is asked again at
// the next roll, rather than leaving the dice silent until the page is reloaded
const loadedRecording = (context, soundUrl) => {
  if (!recordings.has(soundUrl)) {
    recordings.set(soundUrl, fetch(soundUrl)
      .then((response) => (response.ok ? response.arrayBuffer() : Promise.reject(new Error(response.statusText))))
      .then((bytes) => context.decodeAudioData(bytes))
      .catch(() => {
        recordings.delete(soundUrl)
        return null
      }))
  }
  return recordings.get(soundUrl)
}

// "suspended" before a first touch, "interrupted" in Safari when something else took the sound
const openedContext = () => {
  if (!window.AudioContext) return null

  audioContext ??= new AudioContext()
  if (audioContext.state !== "running" && audioContext.state !== "closed") audioContext.resume().catch(() => {})
  return audioContext
}

// soundUrl: the recording; landings: when each die lands, in milliseconds from now. Several dice share the loudness,
// so that a handful of dice is not much louder than one. A recording that cannot be loaded plays nothing
export const playDiceLandings = async (soundUrl, landings) => {
  const context = openedContext()
  if (!context || !diceSoundTurnedOn() || landings.length === 0) return

  const calledAt = context.currentTime
  const recording = await loadedRecording(context, soundUrl)
  if (!recording) return

  const loudness = 1 / Math.sqrt(landings.length)
  landings.forEach(({ after }) => {
    playRecording(context, recording, Math.max(calledAt + (after / 1000), context.currentTime), loudness)
  })
}

// Not once only: a sound put to sleep after the first touch would stay silent
["pointerdown", "keydown"].forEach((eventName) => {
  document.addEventListener(eventName, openedContext, { capture: true })
})
