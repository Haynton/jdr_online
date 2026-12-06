// The room of the video call of a table, on LiveKit, kept for the page (decision of 1 December): the game room is
// replaced as a whole by each refresh of Turbo, which reconnects a new controller (video_call_controller.js), while
// the call must never stop (rule of the project). The controller of the page takes the call back; the call is left
// when no controller of the same table takes it back within a second (another page), or when the page is closed.
// LiveKit is loaded only when someone joins (await import): the other pages never download it
const LEAVE_DELAY = 1000
// The attribute of a person in the room that names who they talk to in an aside (seen by everyone in the room)
const ASIDE_ATTRIBUTE = "aside_with"
// The camera and the microphone chosen in the settings of the game, kept in this browser (a device belongs to one
// computer); nothing kept: the one of the system
const DEVICE_KEYS = { videoinput: "game_room_video_camera", audioinput: "game_room_video_microphone" }
// The volume of the call (the others, 0 to 100) and of each person (by their identity), kept in this browser: what one
// hears, never what the others hear (Anthony's request of 1 December)
const VOLUME_KEY = "game_room_video_volume"
const PERSON_VOLUMES_KEY = "game_room_video_volumes"
const FULL_VOLUME = 100

let activeCall = null
// The call being joined ({ tokenUrl, promise }): a second click (or a second controller) waits for it instead of
// opening a second room with the same identity, which LiveKit would answer by putting one of them out (Julien's review
// of 1 December)
let pendingJoin = null

// The call of this page, whatever its table (the board asks whom one talks to in an aside), or nothing
export const currentCall = () => {
  return activeCall?.joined ? activeCall : null
}

export const callOfTable = (tokenUrl) => {
  return activeCall?.tokenUrl === tokenUrl ? activeCall : null
}

export const takeCall = (call, controller) => {
  call.controller = controller
  clearTimeout(call.leaveTimer)
}

export const releaseCall = (controller) => {
  if (activeCall?.controller !== controller) return

  activeCall.controller = null
  activeCall.leaveTimer = setTimeout(() => { if (!activeCall?.controller) leaveCall() }, LEAVE_DELAY)
}

// asideUrl: where our server announces an aside to the others (GameTables::VideoAsidesController)
export const joinCall = (tokenUrl, controller, asideUrl) => {
  if (pendingJoin?.tokenUrl === tokenUrl) return pendingJoin.promise
  if (activeCall?.tokenUrl === tokenUrl) return Promise.resolve(activeCall)

  // The call of another table still being joined: this one waits for it, then leaves it (openCall)
  const previousJoin = pendingJoin?.promise.catch(() => {}) ?? Promise.resolve()
  const join = { tokenUrl }
  join.promise = previousJoin.then(() => openCall(tokenUrl, controller, asideUrl))
    .finally(() => { if (pendingJoin === join) pendingJoin = null })
  pendingJoin = join
  return join.promise
}

const openCall = async (tokenUrl, controller, asideUrl) => {
  // The call of the room left a moment ago, still waiting for its leave timer: left now, a person is in one call only
  if (activeCall) await leaveCall()

  const livekit = await import("livekit-client")
  const { url, token, identity } = await fetchToken(tokenUrl)
  const room = new livekit.Room({
    adaptiveStream: true, dynacast: true,
    videoCaptureDefaults: chosenDevice("videoinput"), audioCaptureDefaults: chosenDevice("audioinput")
  })
  const call = { tokenUrl, asideUrl, room, livekit, identity, controller, joined: false, leaveTimer: null,
                 asideWith: null, silenced: new Set() }
  activeCall = call
  try {
    listenToRoom(call)
    await room.connect(url, token)
  } catch (error) {
    activeCall = null
    throw error
  }
  call.joined = true
  // The page that asked was replaced while joining: the call waits a second for the controller of the new page
  if (!call.controller?.element.isConnected) releaseCall(call.controller)
  return call
}

export const leaveCall = async () => {
  const call = activeCall
  if (!call) return

  clearTimeout(call.leaveTimer)
  await call.room.disconnect()
  forgetCall(call)
}

export const readVideoDevice = (kind) => {
  try {
    return localStorage.getItem(DEVICE_KEYS[kind]) || ""
  } catch {
    return ""
  }
}

// Kept for the next calls, and changed at once in the call (the camera or the microphone turned on stays on)
export const writeVideoDevice = async (kind, deviceId) => {
  try {
    if (deviceId) {
      localStorage.setItem(DEVICE_KEYS[kind], deviceId)
    } else {
      localStorage.removeItem(DEVICE_KEYS[kind])
    }
  } catch {
    // Storage blocked (private window): the choice lasts for the call
  }
  if (activeCall?.joined) await activeCall.room.switchActiveDevice(kind, deviceId || await systemDevice(kind))
}

export const allParticipants = (room) => {
  return [room.localParticipant, ...room.remoteParticipants.values()]
}

// Whom a person talks to in an aside, or nothing
export const asideOf = (participant) => {
  return participant.attributes?.[ASIDE_ATTRIBUTE] || null
}

// One's microphone reaches the other person only: the LiveKit server refuses it to everyone else. One's camera stays
// seen by all, and one goes on hearing the table. The others see « Aparté » on one's place: our server announces it
// (the attribute), the browser has no right to write it
// The voice is kept to the other person first, then the aside announced: the other way round, a refusal of the
// permissions would leave someone believing they talk aside while the whole table hears them. Either refused,
// everything goes back as it was (Julien's reviews of 1 December: otherwise nobody but one heard them, and nothing
// said so; and a permission refused left asideWith set, which the next person to come in applied again)
export const startAside = async (call, identity) => {
  call.asideWith = identity
  try {
    await applyAsidePermissions(call)
    await announceAside(call, identity)
  } catch (error) {
    await endAside(call).catch(() => {})
    throw error
  }
}

// The voice goes back to the whole table first; the announcement refused, « Aparté » may stay shown to the others
// until one leaves the call: the error says so to the page
export const endAside = async (call) => {
  call.asideWith = null
  await call.room.localParticipant.setTrackSubscriptionPermissions(true)
  await announceAside(call, "")
}

const announceAside = async (call, identity) => {
  const response = await fetch(call.asideUrl, {
    method: "PATCH",
    headers: { "Content-Type": "application/json",
               "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content },
    body: JSON.stringify({ with: identity })
  })
  if (!response.ok) throw new Error(`The aside could not be announced (${response.status})`)
}

// No longer hearing someone, for oneself only: their voice set to nothing in this browser (they still talk to the
// others); and back
export const toggleSilence = (call, identity) => {
  if (call.silenced.has(identity)) {
    call.silenced.delete(identity)
  } else {
    call.silenced.add(identity)
  }
  applyVolume(call, call.room.remoteParticipants.get(identity))
}

export const readCallVolume = () => {
  return volumeFrom(readStored(VOLUME_KEY))
}

export const writeCallVolume = (percent) => {
  writeStored(VOLUME_KEY, percent === FULL_VOLUME ? null : String(percent))
  if (activeCall) activeCall.room.remoteParticipants.forEach((participant) => applyVolume(activeCall, participant))
}

export const readPersonVolume = (identity) => {
  return volumeFrom(personVolumes()[identity])
}

export const writePersonVolume = (identity, percent) => {
  const volumes = personVolumes()
  if (percent === FULL_VOLUME) {
    delete volumes[identity]
  } else {
    volumes[identity] = percent
  }
  writeStored(PERSON_VOLUMES_KEY, Object.keys(volumes).length ? JSON.stringify(volumes) : null)
  if (activeCall) applyVolume(activeCall, activeCall.room.remoteParticipants.get(identity))
  // The settings and the menu of a place show the same volume
  window.dispatchEvent(new CustomEvent("game-room-video-volume:change"))
}

// What one hears of someone: the volume of the call times theirs, nothing while one no longer hears them
const applyVolume = (call, participant) => {
  if (!participant) return

  const silenced = call.silenced.has(participant.identity)
  const level = (readCallVolume() / FULL_VOLUME) * (readPersonVolume(participant.identity) / FULL_VOLUME)
  participant.setVolume(silenced ? 0 : level)
}

const personVolumes = () => {
  try {
    return JSON.parse(readStored(PERSON_VOLUMES_KEY) || "{}")
  } catch {
    return {}
  }
}

const volumeFrom = (stored) => {
  const percent = Number(stored)
  return stored === null || stored === undefined || Number.isNaN(percent) ? FULL_VOLUME : percent
}

const readStored = (key) => {
  try {
    return localStorage.getItem(key)
  } catch {
    return null
  }
}

const writeStored = (key, value) => {
  try {
    if (value === null) {
      localStorage.removeItem(key)
    } else {
      localStorage.setItem(key, value)
    }
  } catch {
    // Storage blocked (private window): the volume lasts for the call
  }
}

// While in an aside, every other person may see one's camera, and only the one of the aside may hear one's voice.
// Set again when someone comes in the room or when one's camera or microphone is published again (a new track)
const applyAsidePermissions = async (call) => {
  if (!call.asideWith) return

  const local = call.room.localParticipant
  const cameraSid = local.getTrackPublication(call.livekit.Track.Source.Camera)?.trackSid
  const permissions = [...call.room.remoteParticipants.keys()].map((identity) => {
    if (identity === call.asideWith) return { participantIdentity: identity, allowAll: true }

    return { participantIdentity: identity, allowAll: false, allowedTrackSids: cameraSid ? [cameraSid] : [] }
  })
  await local.setTrackSubscriptionPermissions(false, permissions)
}

// The device chosen, asked for without failing when it is unplugged: the browser then takes another one
const chosenDevice = (kind) => {
  const deviceId = readVideoDevice(kind)
  return deviceId ? { deviceId: { ideal: deviceId } } : {}
}

// The device of the system: « default » for a microphone, the first camera (cameras have no « default »)
const systemDevice = async (kind) => {
  if (kind === "audioinput") return "default"

  const devices = await navigator.mediaDevices.enumerateDevices()
  return devices.find((device) => device.kind === kind)?.deviceId ?? ""
}

const fetchToken = async (tokenUrl) => {
  const response = await fetch(tokenUrl, {
    method: "POST",
    headers: { Accept: "application/json", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content }
  })
  if (!response.ok) throw new Error(`No token for the video call (${response.status})`)

  return response.json()
}

// Everything that changes in the room shows again on the page of the controller that holds the call now
const listenToRoom = (call) => {
  const { RoomEvent } = call.livekit
  const showAgain = () => call.controller?.showCall()
  const changes = [
    RoomEvent.ParticipantConnected, RoomEvent.ParticipantDisconnected, RoomEvent.TrackSubscribed,
    RoomEvent.TrackUnsubscribed, RoomEvent.TrackMuted, RoomEvent.TrackUnmuted, RoomEvent.LocalTrackPublished,
    RoomEvent.LocalTrackUnpublished, RoomEvent.ActiveSpeakersChanged, RoomEvent.ParticipantAttributesChanged
  ]
  changes.forEach((change) => call.room.on(change, showAgain))
  call.room.on(RoomEvent.TrackSubscribed, (track, _publication, participant) => playSound(call, track, participant))
  call.room.on(RoomEvent.TrackUnsubscribed, (track) => stopSound(call, track))
  call.room.on(RoomEvent.ParticipantConnected, () => applyAsidePermissions(call))
  call.room.on(RoomEvent.LocalTrackPublished, () => applyAsidePermissions(call))
  call.room.on(RoomEvent.ParticipantDisconnected, (participant) => endAsideWithSomeoneGone(call, participant))
  // Left, or put out by the server (someone removed from the table): the places go back to the avatars
  call.room.on(RoomEvent.Disconnected, () => forgetCall(call))
}

// The other person of the aside left the call: one's voice goes back to the whole table
const endAsideWithSomeoneGone = (call, participant) => {
  if (participant.identity === call.asideWith) endAside(call).then(() => call.controller?.showCall())
}

const playSound = (call, track, participant) => {
  if (track.kind !== call.livekit.Track.Kind.Audio) return

  soundsList()?.append(track.attach())
  applyVolume(call, participant)
}

const stopSound = (call, track) => {
  if (track.kind !== call.livekit.Track.Kind.Audio) return

  track.detach().forEach((element) => element.remove())
}

// The sound of the others plays from a list kept out of sight, permanent like the places: a refresh of the room
// never cuts it
const soundsList = () => {
  return document.getElementById("game-room-video-sounds")
}

const forgetCall = (call) => {
  if (activeCall !== call) return

  activeCall = null
  call.controller?.resetPlaces()
  soundsList()?.replaceChildren()
}

addEventListener("pagehide", () => activeCall?.room.disconnect())
