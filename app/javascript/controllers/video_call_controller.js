import { Controller } from "@hotwired/stimulus"
import { showFloatingMessage } from "floating_messages"
import {
  allParticipants, asideOf, callOfTable, endAside, joinCall, leaveCall, readPersonVolume, releaseCall, startAside,
  takeCall, toggleSilence, writePersonVolume
} from "video_call_room"
import { formatPercent } from "controllers/video_volume_controller"

// The video call on the page of the game room (game_rooms/_video), by LiveKit (decision of 1 December: a camera in
// the place of each person, as on the mock-up). Nothing starts by itself: « Rejoindre la visio » asks the server for
// a token (GameTables::VideoTokensController), joins the room of the table and turns on the camera and the
// microphone (a click, so the browser lets the sound of the others play). Each person's camera goes in their place
// (data-video-identity), with their microphone shown cut, a ring while they speak, « Aparté » while they talk in an
// aside, a crossed speaker when one no longer hears them. One turns one's camera and microphone off and on on their
// own; the small menu of the place of someone else stops hearing them, talks to them in an aside, and for the game
// master cuts their microphone for everyone (by our server, which checks the role). The call itself is kept for the
// page by video_call_room.js: it outlives this controller, replaced by each refresh of the room
export default class extends Controller {
  static targets = [
    "places", "microphoneButton", "cameraButton", "personMenu", "personMenuName", "silenceItem", "asideItem",
    "muteItem", "personAbsent", "personVolume", "personVolumeValue", "failedMessage", "deniedMessage",
    "muteFailedMessage", "asideFailedMessage", "asideEndFailedMessage"
  ]
  static values = { tokenUrl: String, muteUrl: String, asideUrl: String }

  connect() {
    const call = callOfTable(this.tokenUrlValue)
    if (call) {
      takeCall(call, this)
      this.showCall()
    } else {
      this.showCallState("off")
    }
  }

  disconnect() {
    releaseCall(this)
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
    if (this.call || this.element.dataset.call === "joining") return

    this.showCallState("joining")
    try {
      await joinCall(this.tokenUrlValue, this, this.asideUrlValue)
    } catch {
      this.showCallState("off")
      return showFloatingMessage(this.failedMessageTarget)
    }
    // Replaced while joining (a refresh of the room): the new controller takes the call, the camera stays off
    if (!this.element.isConnected) return

    await this.changeDevice(() => this.call.room.localParticipant.enableCameraAndMicrophone())
    // The devices are allowed now: the settings of the game can name them
    window.dispatchEvent(new CustomEvent("game-room-video:joined"))
  }

  async leave() {
    await leaveCall()
  }

  async toggleMicrophone() {
    const local = this.call?.room.localParticipant
    if (local) await this.changeDevice(() => local.setMicrophoneEnabled(!local.isMicrophoneEnabled))
  }

  async toggleCamera() {
    const local = this.call?.room.localParticipant
    if (local) await this.changeDevice(() => local.setCameraEnabled(!local.isCameraEnabled))
  }

  // The browser asks for the camera and the microphone: refused (or busy), the person stays in the call, seeing and
  // hearing the others, and is told why their place stays empty
  async changeDevice(change) {
    try {
      await change()
    } catch {
      showFloatingMessage(this.deniedMessageTarget)
    }
    this.showCall()
  }

  // The menu of the place of someone else, under their place (the places cut what overflows them), or above it when
  // the screen has no room under it (Anthony's request: in the middle, it was cut at the bottom of the screen)
  openPersonMenu({ params: { identity, name }, currentTarget }) {
    this.showPersonMenu(identity, name, currentTarget.closest("[data-video-identity]").getBoundingClientRect())
  }

  // A player clicked the token of another player on the board (room_board_controller.js): the same menu, beside it
  openPersonMenuFromBoard({ detail: { identity, name, box } }) {
    this.showPersonMenu(identity, name, box)
  }

  // The game master chose « Parler en aparté » in the menu of a token (room_board_controller.js)
  async toggleAsideFromBoard({ detail: { identity } }) {
    await this.toggleAsideWith(identity)
  }

  showPersonMenu(identity, name, box) {
    if (!this.call) return

    this.menuIdentity = identity
    this.personMenuNameTarget.textContent = name
    this.showPersonMenuItems()
    this.personMenuTarget.showPopover()
    placeMenu(this.personMenuTarget, box)
  }

  // « Message privé »: the chat opens on « /mp » and their name
  writePrivately() {
    const name = this.personMenuNameTarget.textContent
    this.personMenuTarget.hidePopover()
    window.dispatchEvent(new CustomEvent("chat:whisper", { detail: { name } }))
  }

  toggleSilence() {
    if (!this.call) return

    toggleSilence(this.call, this.menuIdentity)
    this.personMenuTarget.hidePopover()
    this.showCall()
  }

  changePersonVolume() {
    const percent = Number(this.personVolumeTarget.value)
    writePersonVolume(this.menuIdentity, percent)
    this.personVolumeValueTarget.textContent = formatPercent(percent)
  }

  async toggleAside() {
    this.personMenuTarget.hidePopover()
    await this.toggleAsideWith(this.menuIdentity)
  }

  // Only with someone in the call: an aside with an absent person would give one's voice to nobody
  async toggleAsideWith(identity) {
    if (!this.call) return
    if (this.call.asideWith !== identity && !this.call.room.remoteParticipants.has(identity)) return

    const ending = this.call.asideWith === identity
    try {
      await (ending ? endAside(this.call) : startAside(this.call, identity))
    } catch {
      showFloatingMessage(ending ? this.asideEndFailedMessageTarget : this.asideFailedMessageTarget)
    }
    this.showCall()
  }

  // The game master cuts the microphone of the person for everyone: our server checks the role and asks LiveKit
  async muteForAll() {
    this.personMenuTarget.hidePopover()
    const participant = this.call?.room.remoteParticipants.get(this.menuIdentity)
    const trackSid = participant?.getTrackPublication(this.call.livekit.Track.Source.Microphone)?.trackSid
    if (!trackSid) return

    const response = await fetch(this.muteUrlValue, {
      method: "POST",
      headers: { "Content-Type": "application/json",
                 "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content },
      body: JSON.stringify({ identity: this.menuIdentity, track_sid: trackSid })
    }).catch(() => null)
    if (!response?.ok) showFloatingMessage(this.muteFailedMessageTarget)
  }

  // Shows the call as it is: in or out, each camera in its place, microphones cut, who speaks, the asides
  showCall() {
    const call = this.call
    if (!call || call.controller !== this) return

    this.showCallState(call.joined ? "on" : "joining")
    if (!this.hasPlacesTarget) return

    allParticipants(call.room).forEach((participant) => this.showParticipant(participant, call))
    this.showOwnButtons(call.room.localParticipant)
  }

  showParticipant(participant, call) {
    const place = this.placesTarget.querySelector(`[data-video-identity="${participant.identity}"]`)
    if (!place) return

    showCamera(place, participant.getTrackPublication(call.livekit.Track.Source.Camera), participant.isLocal)
    place.toggleAttribute("data-microphone-off", !participant.isMicrophoneEnabled)
    place.toggleAttribute("data-speaking", participant.isSpeaking)
    place.toggleAttribute("data-aside", Boolean(asideOf(participant)))
    place.toggleAttribute("data-silenced", call.silenced.has(participant.identity))
  }

  showOwnButtons(local) {
    this.microphoneButtonTargets.forEach((button) => button.setAttribute("aria-pressed", !local.isMicrophoneEnabled))
    this.cameraButtonTargets.forEach((button) => button.setAttribute("aria-pressed", !local.isCameraEnabled))
  }

  showPersonMenuItems() {
    const call = this.call
    const participant = call?.room.remoteParticipants.get(this.menuIdentity)
    this.silenceItemTarget.setAttribute("aria-pressed", Boolean(call?.silenced.has(this.menuIdentity)))
    this.asideItemTarget.setAttribute("aria-pressed", call?.asideWith === this.menuIdentity)
    this.silenceItemTarget.disabled = !participant
    this.asideItemTarget.disabled = !participant
    this.personAbsentTarget.hidden = Boolean(participant)
    if (this.hasMuteItemTarget) this.muteItemTarget.disabled = !participant?.isMicrophoneEnabled
    const percent = readPersonVolume(this.menuIdentity)
    this.personVolumeTarget.value = percent
    this.personVolumeValueTarget.textContent = formatPercent(percent)
  }

  resetPlaces() {
    this.showCallState("off")
    if (!this.hasPlacesTarget) return

    this.placesTarget.querySelectorAll("[data-video-identity]").forEach((place) => {
      place.querySelector("video")?.remove()
      PLACE_STATES.forEach((state) => place.removeAttribute(state))
    })
  }

  // In or out of the call: the line of the cameras shows one's own place or not (video_island_controller.js)
  showCallState(state) {
    if (this.element.dataset.call === state) return

    this.element.dataset.call = state
    window.dispatchEvent(new CustomEvent("game-room-video:change"))
  }

  get call() {
    return callOfTable(this.tokenUrlValue)
  }
}

const MENU_MARGIN = 8
const MENU_GAP = 4

const placeMenu = (menu, place) => {
  const height = menu.offsetHeight
  const roomUnder = innerHeight - place.bottom - MENU_GAP - MENU_MARGIN
  const top = roomUnder >= height ? place.bottom + MENU_GAP : place.top - MENU_GAP - height
  menu.style.top = `${Math.max(MENU_MARGIN, Math.min(top, innerHeight - height - MENU_MARGIN))}px`
  menu.style.left = `${Math.max(MENU_MARGIN, Math.min(place.left, innerWidth - menu.offsetWidth - MENU_MARGIN))}px`
}

const PLACE_STATES = ["data-camera-on", "data-microphone-off", "data-speaking", "data-aside", "data-silenced"]

// A camera turned on shows in its place, over the avatar; turned off, the avatar comes back. One's own image is seen
// as in a mirror, and never heard (it is one's own voice)
const showCamera = (place, publication, isLocal) => {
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
