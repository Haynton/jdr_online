// The room of the video call of a table, on LiveKit, kept for the page (decision of 1 December): the game room is
// replaced as a whole by each refresh of Turbo, which reconnects a new controller (video_call_controller.js), while
// the call must never stop (rule of the project). The controller of the page takes the call back; the call is left
// when no controller of the same table takes it back within a second (another page), or when the page is closed.
// LiveKit is loaded only when someone joins (await import): the other pages never download it
const LEAVE_DELAY = 1000
// The attribute of a person in the room that names who they talk to in an aside (seen by everyone in the room)
const ASIDE_ATTRIBUTE = "aside_with"

let activeCall = null

export function callOfTable(tokenUrl) {
  return activeCall?.tokenUrl === tokenUrl ? activeCall : null
}

export function takeCall(call, controller) {
  call.controller = controller
  clearTimeout(call.leaveTimer)
}

export function releaseCall(controller) {
  if (activeCall?.controller !== controller) return

  activeCall.controller = null
  activeCall.leaveTimer = setTimeout(() => { if (!activeCall?.controller) leaveCall() }, LEAVE_DELAY)
}

export async function joinCall(tokenUrl, controller) {
  if (activeCall) return activeCall

  const livekit = await import("livekit-client")
  const { url, token, identity } = await fetchToken(tokenUrl)
  const room = new livekit.Room({ adaptiveStream: true, dynacast: true })
  const call = { tokenUrl, room, livekit, identity, controller, joined: false, leaveTimer: null,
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
  return call
}

export async function leaveCall() {
  const call = activeCall
  if (!call) return

  clearTimeout(call.leaveTimer)
  await call.room.disconnect()
  forgetCall(call)
}

export function allParticipants(room) {
  return [room.localParticipant, ...room.remoteParticipants.values()]
}

// Whom a person talks to in an aside, or nothing
export function asideOf(participant) {
  return participant.attributes?.[ASIDE_ATTRIBUTE] || null
}

// One's microphone reaches the other person only: the LiveKit server refuses it to everyone else. One's camera stays
// seen by all, and one goes on hearing the table. The others see « Aparté » on one's place (the attribute)
export async function startAside(call, identity) {
  call.asideWith = identity
  await applyAsidePermissions(call)
  await call.room.localParticipant.setAttributes({ [ASIDE_ATTRIBUTE]: identity })
}

export async function endAside(call) {
  call.asideWith = null
  await call.room.localParticipant.setTrackSubscriptionPermissions(true)
  await call.room.localParticipant.setAttributes({ [ASIDE_ATTRIBUTE]: "" })
}

// No longer hearing someone, for oneself only: their voice set to nothing in this browser (they still talk to the
// others); and back
export function toggleSilence(call, identity) {
  if (call.silenced.has(identity)) {
    call.silenced.delete(identity)
  } else {
    call.silenced.add(identity)
  }
  call.room.remoteParticipants.get(identity)?.setVolume(call.silenced.has(identity) ? 0 : 1)
}

// While in an aside, every other person may see one's camera, and only the one of the aside may hear one's voice.
// Set again when someone comes in the room or when one's camera or microphone is published again (a new track)
async function applyAsidePermissions(call) {
  if (!call.asideWith) return

  const local = call.room.localParticipant
  const cameraSid = local.getTrackPublication(call.livekit.Track.Source.Camera)?.trackSid
  const permissions = [...call.room.remoteParticipants.keys()].map((identity) => {
    if (identity === call.asideWith) return { participantIdentity: identity, allowAll: true }

    return { participantIdentity: identity, allowAll: false, allowedTrackSids: cameraSid ? [cameraSid] : [] }
  })
  await local.setTrackSubscriptionPermissions(false, permissions)
}

async function fetchToken(tokenUrl) {
  const response = await fetch(tokenUrl, {
    method: "POST",
    headers: { Accept: "application/json", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content }
  })
  if (!response.ok) throw new Error(`No token for the video call (${response.status})`)

  return response.json()
}

// Everything that changes in the room shows again on the page of the controller that holds the call now
function listenToRoom(call) {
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
function endAsideWithSomeoneGone(call, participant) {
  if (participant.identity === call.asideWith) endAside(call).then(() => call.controller?.showCall())
}

function playSound(call, track, participant) {
  if (track.kind !== call.livekit.Track.Kind.Audio) return

  soundsList()?.append(track.attach())
  if (call.silenced.has(participant.identity)) participant.setVolume(0)
}

function stopSound(call, track) {
  if (track.kind !== call.livekit.Track.Kind.Audio) return

  track.detach().forEach((element) => element.remove())
}

// The sound of the others plays from a list kept out of sight, permanent like the places: a refresh of the room
// never cuts it
function soundsList() {
  return document.getElementById("game-room-video-sounds")
}

function forgetCall(call) {
  if (activeCall !== call) return

  activeCall = null
  call.controller?.resetPlaces()
  soundsList()?.replaceChildren()
}

addEventListener("pagehide", () => activeCall?.room.disconnect())
