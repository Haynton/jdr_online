import { Controller } from "@hotwired/stimulus"
import { showFloatingMessage } from "floating_messages"

// The video call of the game room (game_rooms/_video), by LiveKit (decision of 1 December: a camera in the place of
// each person, as on the mock-up, free to begin with LiveKit Cloud). Nothing starts by itself: « Rejoindre la visio »
// asks the server for a token (GameTables::VideoTokensController), joins the room of the table and turns on the
// camera and the microphone (a click, so the browser lets the sound of the others play). Each person's camera goes
// in their place (data-video-identity), with their microphone shown cut and a ring while they speak; the sound of
// the others plays from a list kept out of sight. The camera and the microphone are turned off and on independently.
//
// The call outlives this controller: the game room is replaced as a whole by each refresh of Turbo, which reconnects
// a new controller, while the call must never stop (rule of the project). It is kept here, for the page, and the new
// controller takes it back; it is left when no controller of the same table takes it back (another page) or when the
// page is closed. LiveKit is loaded only when someone joins (await import): the other pages never download it
const LEAVE_DELAY = 1000

let activeCall = null

export default class extends Controller {
  static targets = ["places", "microphoneButton", "cameraButton", "failedMessage", "deniedMessage"]
  static values = { tokenUrl: String }

  connect() {
    if (activeCall?.tokenUrl === this.tokenUrlValue) {
      activeCall.controller = this
      clearTimeout(activeCall.leaveTimer)
      this.showCall()
    } else {
      this.element.dataset.call = "off"
    }
  }

  disconnect() {
    if (activeCall?.controller !== this) return

    activeCall.controller = null
    activeCall.leaveTimer = setTimeout(() => { if (!activeCall?.controller) leaveCall() }, LEAVE_DELAY)
  }

  // The places come back when the list, permanent, is put in the new page, and when the server sends new places
  // (someone joined the table): their cameras are put back in them
  placesTargetConnected(places) {
    this.placesObserver?.disconnect()
    this.placesObserver = new MutationObserver(() => this.showCall())
    this.placesObserver.observe(places, { childList: true })
    this.showCall()
  }

  placesTargetDisconnected() {
    this.placesObserver?.disconnect()
  }

  async join() {
    if (activeCall) return

    this.element.dataset.call = "joining"
    try {
      activeCall = await joinCall(this.tokenUrlValue, this)
    } catch {
      activeCall = null
      this.element.dataset.call = "off"
      return showFloatingMessage(this.failedMessageTarget)
    }
    await this.turnOnCameraAndMicrophone()
  }

  async leave() {
    await leaveCall()
  }

  async toggleMicrophone() {
    const local = activeCall?.room.localParticipant
    if (!local) return

    await this.changeDevice(() => local.setMicrophoneEnabled(!local.isMicrophoneEnabled))
  }

  async toggleCamera() {
    const local = activeCall?.room.localParticipant
    if (!local) return

    await this.changeDevice(() => local.setCameraEnabled(!local.isCameraEnabled))
  }

  // The browser asks for the camera and the microphone: refused (or busy), the person stays in the call, seeing and
  // hearing the others, and is told why their place stays empty
  async turnOnCameraAndMicrophone() {
    await this.changeDevice(() => activeCall.room.localParticipant.enableCameraAndMicrophone())
  }

  async changeDevice(change) {
    try {
      await change()
    } catch {
      showFloatingMessage(this.deniedMessageTarget)
    }
    this.showCall()
  }

  // Shows the call as it is: in or out, each camera in its place, microphones cut, who speaks
  showCall() {
    if (!activeCall || activeCall.controller !== this) return

    this.element.dataset.call = activeCall.joined ? "on" : "joining"
    if (!this.hasPlacesTarget) return

    const { room, livekit } = activeCall
    allParticipants(room).forEach((participant) => this.showParticipant(participant, livekit))
    this.showOwnButtons(room.localParticipant)
  }

  showParticipant(participant, livekit) {
    const place = this.placesTarget.querySelector(`[data-video-identity="${participant.identity}"]`)
    if (!place) return

    showCamera(place, participant.getTrackPublication(livekit.Track.Source.Camera), participant.isLocal)
    place.toggleAttribute("data-microphone-off", !participant.isMicrophoneEnabled)
    place.toggleAttribute("data-speaking", participant.isSpeaking)
  }

  showOwnButtons(local) {
    this.microphoneButtonTargets.forEach((button) => button.setAttribute("aria-pressed", !local.isMicrophoneEnabled))
    this.cameraButtonTargets.forEach((button) => button.setAttribute("aria-pressed", !local.isCameraEnabled))
  }

  resetPlaces() {
    this.element.dataset.call = "off"
    if (!this.hasPlacesTarget) return

    this.placesTarget.querySelectorAll("[data-video-identity]").forEach((place) => {
      place.querySelector("video")?.remove()
      place.removeAttribute("data-camera-on")
      place.removeAttribute("data-microphone-off")
      place.removeAttribute("data-speaking")
    })
  }
}

async function joinCall(tokenUrl, controller) {
  const livekit = await import("livekit-client")
  const { url, token } = await fetchToken(tokenUrl)
  const room = new livekit.Room({ adaptiveStream: true, dynacast: true })
  const call = { tokenUrl, room, livekit, controller, joined: false, leaveTimer: null }
  listenToRoom(call)
  await room.connect(url, token)
  call.joined = true
  return call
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
    RoomEvent.LocalTrackUnpublished, RoomEvent.ActiveSpeakersChanged
  ]
  changes.forEach((change) => call.room.on(change, showAgain))
  call.room.on(RoomEvent.TrackSubscribed, (track) => playSound(call, track))
  call.room.on(RoomEvent.TrackUnsubscribed, (track) => stopSound(call, track))
  // Left, or put out by the server (someone removed from the table): the places go back to the avatars
  call.room.on(RoomEvent.Disconnected, () => forgetCall(call))
}

function playSound(call, track) {
  if (track.kind !== call.livekit.Track.Kind.Audio) return

  soundsList()?.append(track.attach())
}

// The sound of the others plays from a list kept out of sight, permanent like the places: a refresh of the room
// never cuts it
function soundsList() {
  return document.getElementById("game-room-video-sounds")
}

function stopSound(call, track) {
  if (track.kind !== call.livekit.Track.Kind.Audio) return

  track.detach().forEach((element) => element.remove())
}

async function leaveCall() {
  const call = activeCall
  if (!call) return

  clearTimeout(call.leaveTimer)
  await call.room.disconnect()
  forgetCall(call)
}

function forgetCall(call) {
  if (activeCall !== call) return

  activeCall = null
  call.controller?.resetPlaces()
  soundsList()?.replaceChildren()
}

function allParticipants(room) {
  return [room.localParticipant, ...room.remoteParticipants.values()]
}

// A camera turned on shows in its place, over the avatar; turned off, the avatar comes back. One's own image is seen
// as in a mirror, and never heard (it is one's own voice)
function showCamera(place, publication, isLocal) {
  const track = publication?.track
  const video = place.querySelector("video")
  if (!track || publication.isMuted) {
    video?.remove()
    place.removeAttribute("data-camera-on")
    return
  }
  if (video && track.attachedElements.includes(video)) return

  video?.remove()
  const newVideo = track.attach()
  newVideo.className = isLocal ? "absolute inset-0 size-full -scale-x-100 object-cover" : "absolute inset-0 size-full object-cover"
  newVideo.muted = true
  place.prepend(newVideo)
  place.setAttribute("data-camera-on", "")
}

addEventListener("pagehide", () => activeCall?.room.disconnect())
