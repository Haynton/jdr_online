import { Controller } from "@hotwired/stimulus"

// « Hors combat » at the end of the fighters of the game room (game_rooms/_out_of_fight_button, _out_of_fight): its
// button opens the list of those out of the fight above it; Escape, a click elsewhere or the button again close it.
// The strip sent again by the server (a fighter added) takes it away with it
const SCREEN_MARGIN = 16
const TOOLS_ID = "game-room-toolbar"
const CARD_IDS = ["game-room-game-master-dock", "game-room-player-turn-card"]

export default class extends Controller {
  static targets = ["button", "list"]

  toggle() {
    if (this.listTarget.hidden) return this.open()

    this.close()
  }

  open() {
    this.listTarget.hidden = false
    this.placeList()
    this.buttonTarget.setAttribute("aria-expanded", "true")
  }

  // Above the button, its right edge on the button's, kept on the screen and beside the tools of the room: the side
  // of the strip is narrower than the list when few fighters are left
  placeList() {
    const side = this.element.getBoundingClientRect()
    const button = this.buttonTarget.getBoundingClientRect()
    const width = this.listTarget.offsetWidth
    const left = Math.min(Math.max(button.right - width, this.leftmostEdge()), window.innerWidth - width - SCREEN_MARGIN)
    this.listTarget.style.right = `${side.right - left - width}px`
    // Its gap above them is its own margin (mb-3)
    this.listTarget.style.bottom = `${side.bottom - this.lowestTop(left, left + width)}px`
  }

  // Above the strip, and above the card of the turn when the list runs over it
  lowestTop(left, right) {
    const tops = CARD_IDS.map((id) => document.getElementById(id)?.getBoundingClientRect())
      .filter((card) => card?.width && card.left < right && card.right > left)
      .map((card) => card.top)
    return Math.min(this.element.getBoundingClientRect().top, ...tops)
  }

  // The tools stand at the left of the screen from 768 px (the list keeps right of them), under the board on a phone
  leftmostEdge() {
    const tools = document.getElementById(TOOLS_ID)?.getBoundingClientRect()
    const besideTheTools = tools?.width && tools.right < this.buttonTarget.getBoundingClientRect().left
    return besideTheTools ? tools.right + SCREEN_MARGIN / 2 : SCREEN_MARGIN
  }

  close() {
    if (this.listTarget.hidden) return

    this.listTarget.hidden = true
    this.buttonTarget.setAttribute("aria-expanded", "false")
  }

  // Its Escape stops here: the room would otherwise ask « Quitter la partie ? »
  closeWithEscape(event) {
    if (this.listTarget.hidden) return

    event.preventDefault()
    this.close()
    this.buttonTarget.focus()
  }

  closeOutside({ target }) {
    if (!target.isConnected || this.element.contains(target)) return

    this.close()
  }
}
