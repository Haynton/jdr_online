// The sound of the dice of a roll (shared/_dice_roll_card): a real die thrown on a table, recorded by Anthony
// (app/assets/sounds/die_thrown_on_table.m4a, decision of 28 November, after several sounds made by the browser that never
// sounded right), played by the browser (Web Audio) when each die lands, each a little higher or lower, like real
// dice. Played only for who rolled, and only when they have not turned it off in the settings of the game
// (game_rooms/settings/_video, kept in this browser: localStorage, a convenience of each player). A browser plays a
// sound only once the page has been touched: the first touch or key opens the sound, ready for the first roll
export const DICE_SOUND_KEY = "game_room_dice_sound"
const TURNED_OFF = "off"
// Each die a little higher or lower than the recording, up to this share
const PITCH_SPREAD = 0.08

let audioContext = null
let output = null
const recordings = new Map()

export function diceSoundTurnedOn() {
  try {
    return localStorage.getItem(DICE_SOUND_KEY) !== TURNED_OFF
  } catch {
    return true
  }
}

export function turnDiceSound(on) {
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

// soundUrl: the recording; landings: when each die lands, in milliseconds from now. Several dice share the loudness,
// so that a handful of dice is not much louder than one. A recording that cannot be loaded plays nothing
export async function playDiceLandings(soundUrl, landings) {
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

function playRecording(context, recording, startTime, loudness) {
  const volume = context.createGain()
  volume.gain.value = loudness
  volume.connect(soundOutput(context))

  const sound = context.createBufferSource()
  sound.buffer = recording
  sound.playbackRate.value = 1 - PITCH_SPREAD + (Math.random() * PITCH_SPREAD * 2)
  sound.connect(volume)
  sound.start(startTime)
}

// Loaded once per page, then kept
function loadedRecording(context, soundUrl) {
  if (!recordings.has(soundUrl)) {
    recordings.set(soundUrl, fetch(soundUrl)
      .then((response) => response.arrayBuffer())
      .then((bytes) => context.decodeAudioData(bytes))
      .catch(() => null))
  }
  return recordings.get(soundUrl)
}

function openedContext() {
  if (!window.AudioContext) return null

  audioContext ??= new AudioContext()
  if (audioContext.state === "suspended") audioContext.resume()
  return audioContext
}

// Every die goes through a limiter on its way out, so that several dice landing together never crackle; slow enough to
// let the very start of the impact through
function soundOutput(context) {
  if (output) return output

  output = new DynamicsCompressorNode(context, { threshold: -4, knee: 4, ratio: 8, attack: 0.012, release: 0.15 })
  output.connect(context.destination)
  return output
}

["pointerdown", "keydown"].forEach((eventName) => {
  document.addEventListener(eventName, openedContext, { once: true, capture: true })
})
