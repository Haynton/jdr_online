import { Controller } from "@hotwired/stimulus"

// The roll the game master asks from a player (game_rooms/_roll_request_prompt): open as soon as it is on the page,
// kept open until the player rolls (Escape does nothing), then closed by « Fermer »
export default class extends Controller {
  static values = { awaited: Boolean }

  connect() {
    // Back then Forward: Turbo shows its copy of the page, the window marked open but no longer modal
    if (this.element.open) this.element.removeAttribute("open")
    this.element.showModal()
    this.element.focus()
  }

  cancel(event) {
    if (this.awaitedValue) event.preventDefault()
  }

  // Chrome closes it anyway on Escape while the page has had no click or key since it opened: it opens again while
  // the roll waits
  reopen() {
    if (!this.element.isConnected || !this.awaitedValue) return

    this.element.showModal()
    this.element.focus()
  }

  close() {
    this.awaitedValue = false
    this.element.close()
    this.element.remove()
  }
}
