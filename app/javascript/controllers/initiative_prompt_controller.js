import { Controller } from "@hotwired/stimulus"

// The roll of initiative asked from a player (game_rooms/_initiative_prompt): open as soon as it is on the page, and
// kept open until the player rolls (Escape does nothing)
export default class extends Controller {
  connect() {
    this.element.showModal()
    this.element.focus()
  }

  keepOpen(event) {
    event.preventDefault()
  }

  // Chrome closes it anyway on Escape while the page has had no click or key since it opened (its cancel cannot be
  // prevented then): it opens again. Once rolled, the server replaces the whole window
  reopen() {
    if (!this.element.isConnected) return

    this.element.showModal()
    this.element.focus()
  }
}
