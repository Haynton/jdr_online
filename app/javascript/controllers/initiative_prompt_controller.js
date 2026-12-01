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
}
