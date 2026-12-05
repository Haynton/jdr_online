import { Controller } from "@hotwired/stimulus"

// « Hors combat » at the end of the fighters of the game room (game_rooms/_out_of_fight_button, _out_of_fight): its
// button opens the list of those out of the fight above it; Escape, a click elsewhere or the button again close it.
// The strip sent again by the server (a fighter added) takes it away with it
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

  // Above the button, its right edge on the button's, kept inside the side of the strip
  placeList() {
    const side = this.element.getBoundingClientRect()
    const button = this.buttonTarget.getBoundingClientRect()
    const right = Math.min(side.right - button.right, side.width - this.listTarget.offsetWidth)
    this.listTarget.style.right = `${Math.max(0, right)}px`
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
