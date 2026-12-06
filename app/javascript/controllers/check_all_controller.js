import { Controller } from "@hotwired/stimulus"

// A button that ticks every box of a list (« Tous les joueurs »), or unticks them all when they all are; it stays
// pressed while they all are
export default class extends Controller {
  static targets = ["box", "button"]

  connect() {
    this.showState()
  }

  toggle() {
    const tickAll = !this.allTicked()
    this.boxTargets.forEach((box) => { box.checked = tickAll })
    this.showState()
  }

  showState() {
    if (!this.hasButtonTarget) return

    this.buttonTarget.setAttribute("aria-pressed", String(this.allTicked()))
  }

  allTicked() {
    return this.boxTargets.length > 0 && this.boxTargets.every((box) => box.checked)
  }
}
