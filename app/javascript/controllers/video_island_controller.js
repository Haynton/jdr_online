import { Controller } from "@hotwired/stimulus"

// The cameras of the game room (game_rooms/_video): three sizes, made smaller or larger by the buttons of the pill
// under them, opened in the middle, folded (a single button « Visio » unfolds them; it also stands for the line when
// it has no room, and then opens the call in the middle), and shown or not from the settings
// (game_rooms/settings/_video). All kept in this browser (localStorage: a convenience of each viewer), and told to each
// other by the event game-room-video:change on window, so that the cameras and the settings always agree. Without
// JavaScript, the cameras stay small and unfolded, without their buttons
export const VIDEO_SIZES = ["small", "medium", "large", "xlarge"]
export const VIDEO_KEYS = {
  size: "game_room_video_size", folded: "game_room_video_folded", hidden: "game_room_video_hidden",
  stage: "game_room_video_stage", ownHidden: "game_room_video_own_hidden"
}
// The line shows 7 places at most (decision of 1 December: larger places rather than a line of 8 small ones); the
// others show in the call in the middle, opened by « +1 » after the line
const MAX_PLACES_ON_THE_LINE = 7
// Under this width, a place would be under 60 px high (16:9): the line folds by itself (decision)
const SMALLEST_PLACE_WIDTH = 107
const PLACES_GAP = 8
const MORE_PLACES_WIDTH = 40
// In the middle: the gap between two places (gap-3), the largest place (w-80) and the room of the pill under them
const STAGE_GAP = 12
const STAGE_LARGEST_PLACE = 320
const STAGE_PILL_HEIGHT = 64
// In the middle, the call ends this far above the strip of the fighters, whose card in the middle can be tall (« la
// visio est cachée par la card », Anthony, 5 December: the card hid the cameras and « Revenir en haut »); never lower
// than the islands at the bottom (bottom-22)
const STAGE_GAP_ABOVE_STRIP = 16
const STAGE_LOWEST_BOTTOM = 88
const STRIP_ID = "game-room-combat-strip"
// The room kept around the line for the island at the top right (max-w-[calc(100%-25rem)]): the name of the table
// has no island any more (decision of Anthony, 4 December)
const ROOM_FOR_THE_ISLAND_ON_THE_RIGHT = 400

export function readVideoSetting(key) {
  try {
    return localStorage.getItem(key)
  } catch {
    return null
  }
}

export function writeVideoSetting(key, value) {
  try {
    if (value) {
      localStorage.setItem(key, value)
    } else {
      localStorage.removeItem(key)
    }
  } catch {
    // Storage blocked (private window): the choice lasts until the page is left
  }
  window.dispatchEvent(new CustomEvent("game-room-video:change"))
}

export default class extends Controller {
  static targets = ["controls", "smaller", "larger", "places", "unfold", "morePlaces", "morePlacesCount", "ownPlaceButton"]

  connect() {
    // The room of the call in the middle changes with the window, a panel opened, the chat shown or hidden: the places follow
    this.stageObserver = new ResizeObserver(() => this.fitStagePlaces())
    this.stageObserver.observe(this.element)
    this.followTheStrip()
    this.refresh()
  }

  disconnect() {
    this.stageObserver?.disconnect()
    this.stripObserver?.disconnect()
    this.stripReplacedObserver?.disconnect()
  }

  // The strip of the fighters grows and shrinks (the card of the turn), and is sent again whole (a Turbo Stream
  // replaces it): the call in the middle follows its top
  followTheStrip() {
    this.stripObserver = new ResizeObserver(() => this.fitStagePlaces())
    this.stripReplacedObserver = new MutationObserver(() => this.watchTheStrip())
    const strip = document.getElementById(STRIP_ID)
    if (strip?.parentElement) this.stripReplacedObserver.observe(strip.parentElement, { childList: true })
    this.watchTheStrip()
  }

  watchTheStrip() {
    this.stripObserver.disconnect()
    const strip = document.getElementById(STRIP_ID)
    if (strip) this.stripObserver.observe(strip)
    this.fitStagePlaces()
  }

  // The list of places is permanent (data-turbo-permanent): after a Turbo visit from one room to another, Turbo puts it
  // back in the new page only after this controller has connected (a placeholder holds its spot until then)
  placesTargetConnected() {
    this.refresh()
  }

  // Being permanent, the list would keep the people of the page before: someone who joined the table, refreshed in by
  // the server (ParticipationBroadcasts), would never show. The places of the new page come into the list before it
  // is rendered; the list itself stays (the call, when it comes, must never be reloaded)
  takeNewPlaces(event) {
    if (!this.hasPlacesTarget) return

    const newPlaces = event.detail.newBody.querySelector(`#${this.placesTarget.id}`)
    if (newPlaces) this.placesTarget.replaceChildren(...newPlaces.children)
    this.refresh()
  }

  smaller() {
    this.changeSize(-1)
  }

  larger() {
    this.changeSize(1)
  }

  changeSize(step) {
    const index = Math.min(Math.max(VIDEO_SIZES.indexOf(this.size) + step, 0), VIDEO_SIZES.length - 1)
    writeVideoSetting(VIDEO_KEYS.size, index === 0 ? null : VIDEO_SIZES[index])
  }

  // One's own place, from the pill (the same choice as « Afficher ma vignette » in the settings)
  toggleOwnPlace() {
    writeVideoSetting(VIDEO_KEYS.ownHidden, readVideoSetting(VIDEO_KEYS.ownHidden) === "true" ? null : "true")
  }

  toggle() {
    writeVideoSetting(VIDEO_KEYS.folded, this.folded ? null : "true")
  }

  // « Visio »: back from folded; when the line has no room, the call opens in the middle instead
  unfold() {
    if (this.cramped) {
      this.enterStage()
    } else {
      writeVideoSetting(VIDEO_KEYS.folded, null)
    }
  }

  enterStage() {
    writeVideoSetting(VIDEO_KEYS.stage, "true")
  }

  // « Revenir en haut », or Escape while the call is in the middle (a window open above keeps its own Escape)
  leaveStage(event) {
    if (!this.stage || (event?.type === "keydown" && document.querySelector("dialog[open]"))) return

    writeVideoSetting(VIDEO_KEYS.stage, null)
  }

  // Reads the choices kept in this browser and shows them
  refresh() {
    if (!this.hasPlacesTarget) return

    const savedSize = readVideoSetting(VIDEO_KEYS.size)
    this.size = VIDEO_SIZES.includes(savedSize) ? savedSize : VIDEO_SIZES[0]
    this.folded = readVideoSetting(VIDEO_KEYS.folded) === "true"
    this.stage = readVideoSetting(VIDEO_KEYS.stage) === "true"
    this.cramped = this.lineHasNoRoom(ROOM_FOR_THE_ISLAND_ON_THE_RIGHT)
    const shownAsButton = !this.stage && (this.folded || this.cramped)
    this.element.dataset.size = this.stage ? "stage" : this.size
    this.element.hidden = readVideoSetting(VIDEO_KEYS.hidden) === "true"
    this.placesTarget.hidden = shownAsButton
    this.showPlacesOnTheLine(shownAsButton)
    this.fitStagePlaces()
    this.controlsTarget.hidden = shownAsButton
    this.unfoldTarget.hidden = !shownAsButton
    this.smallerTarget.disabled = this.size === VIDEO_SIZES[0]
    this.largerTarget.disabled = this.size === VIDEO_SIZES.at(-1)
    const ownHidden = readVideoSetting(VIDEO_KEYS.ownHidden) === "true"
    this.ownPlaceButtonTargets.forEach((button) => button.setAttribute("aria-pressed", String(ownHidden)))
  }

  // In the middle, the largest places (320 px at most, 16:9) that all fit in the room left between the panels, the
  // chat and the islands (Anthony's request of 1 December: they never run over them), in as many columns as suits them
  fitStagePlaces() {
    if (!this.stage || !this.hasPlacesTarget) return

    this.keepAboveTheStrip()
    const count = this.placesShown().length
    if (count === 0) return

    const room = this.element.getBoundingClientRect()
    const height = room.height - STAGE_PILL_HEIGHT
    let best = stageLayout(1, count, room.width, height)
    for (let columns = 2; columns <= count; columns += 1) {
      const layout = stageLayout(columns, count, room.width, height)
      if (layout.width > best.width) best = layout
    }
    this.element.style.setProperty("--stage-place-width", `${best.width}px`)
    this.element.style.setProperty("--stage-row-width", `${best.rowWidth}px`)
  }

  // Its foot just above the top of the strip of the fighters, measured from the foot of the room
  keepAboveTheStrip() {
    const strip = document.getElementById(STRIP_ID)
    const room = this.element.offsetParent
    if (!strip || !room || strip.hidden || strip.offsetHeight === 0) {
      this.element.style.removeProperty("--stage-bottom")
      return
    }

    const stripHeight = room.getBoundingClientRect().bottom - strip.getBoundingClientRect().top
    const bottom = Math.max(STAGE_LOWEST_BOTTOM, stripHeight + STAGE_GAP_ABOVE_STRIP)
    this.element.style.setProperty("--stage-bottom", `${bottom}px`)
  }

  // On the line, the first 7 places, one's own always among them (it takes the last one when it is further); in the
  // middle, everyone. The others counted on « +N »
  showPlacesOnTheLine(shownAsButton) {
    const places = this.placesShown()
    const shown = this.stage ? places : this.placesOnTheLine(places)
    for (const place of this.placesTarget.children) place.hidden = !shown.includes(place)
    const others = places.length - shown.length
    this.morePlacesTarget.hidden = this.stage || shownAsButton || others === 0
    this.morePlacesCountTarget.textContent = `+${others}`
  }

  placesOnTheLine(places) {
    if (places.length <= MAX_PLACES_ON_THE_LINE) return places

    const first = places.slice(0, MAX_PLACES_ON_THE_LINE)
    const own = places.find((place) => place.hasAttribute("data-video-own"))
    if (!own || first.includes(own)) return first

    return [...first.slice(0, -1), own]
  }

  // Everyone, without one's own place when one does not want to see oneself (Paramètres › Visio et son), once in the
  // call: before, it holds « Rejoindre la visio »
  placesShown() {
    const places = [...this.placesTarget.children]
    const inCall = this.element.dataset.call === "on"
    if (!inCall || readVideoSetting(VIDEO_KEYS.ownHidden) !== "true") return places

    return places.filter((place) => !place.hasAttribute("data-video-own"))
  }

  // The places at their smallest (60 px high), and « +N », do not fit in the room the islands at the top leave
  lineHasNoRoom(islandsRoom) {
    const allCount = this.placesShown().length
    const count = Math.min(allCount, MAX_PLACES_ON_THE_LINE)
    const moreButton = allCount > MAX_PLACES_ON_THE_LINE ? MORE_PLACES_WIDTH + PLACES_GAP : 0
    const needed = count * SMALLEST_PLACE_WIDTH + (count - 1) * PLACES_GAP + moreButton
    return needed > window.innerWidth - islandsRoom
  }
}

// The width of the places in the middle with this many columns: as wide as the room lets them, in width and in height
// (16:9), never more than the largest place
function stageLayout(columns, count, roomWidth, roomHeight) {
  const rows = Math.ceil(count / columns)
  const byWidth = (roomWidth - (columns - 1) * STAGE_GAP) / columns
  const byHeight = ((roomHeight - (rows - 1) * STAGE_GAP) / rows) * (16 / 9)
  const width = Math.max(0, Math.floor(Math.min(STAGE_LARGEST_PLACE, byWidth, byHeight)))
  return { width, rowWidth: columns * width + (columns - 1) * STAGE_GAP }
}
