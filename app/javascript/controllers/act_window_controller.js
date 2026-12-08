import { Controller } from "@hotwired/stimulus"

// « Agir » of the game master's bottom: the card of the one who plays, as a window above it. The strip is sent again
// at each turn, so whether it is open is kept here and put back on connect: a window never closes by itself.
let openedByTheGameMaster = false

export default class extends Controller {
  static targets = ["window", "opener"]

  connect() {
    this.show(openedByTheGameMaster)
  }

  toggle() {
    this.show(this.windowTarget.hidden)
  }

  // Échap closes the window of an attack or of a roll first, the card stays under it
  close() {
    if (this.windowTarget.hidden || document.querySelector("dialog[open]")) return

    this.show(false)
    this.openerTarget.focus()
  }

  show(opened) {
    openedByTheGameMaster = opened
    this.windowTarget.hidden = !opened
    this.openerTarget.setAttribute("aria-expanded", String(opened))
  }
}
