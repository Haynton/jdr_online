import { Controller } from "@hotwired/stimulus"

// The window of a roll of « Attaquer » of a creature, for the game master (attack_rolls/_roll_window): once its die
// stops (dice-roll-animation:settled), « Lancer les dégâts » takes the focus after a hit; a miss, or the damage rolled,
// and the window goes away by itself a moment later, like the big die of the panel « Dés ». Its cross and Escape close
// it at any time
const SHOWN_AFTER_SETTLING = 2200
const FADE_DURATION = 300

export default class extends Controller {
  static targets = ["next"]
  static values = { leaves: Boolean }

  disconnect() {
    clearTimeout(this.leaveTimer)
    clearTimeout(this.removeTimer)
  }

  settled() {
    if (this.hasNextTarget) this.nextTarget.focus()
    if (this.leavesValue) this.leaveTimer = setTimeout(() => this.close(), SHOWN_AFTER_SETTLING)
  }

  // Escape closes this window only, never the room behind it (« Quitter la partie ? »)
  close(event) {
    if (event?.type === "keydown") event.preventDefault()
    if (this.element.dataset.leaving !== undefined) return

    this.element.dataset.leaving = ""
    this.removeTimer = setTimeout(() => this.element.remove(), FADE_DURATION)
  }
}
