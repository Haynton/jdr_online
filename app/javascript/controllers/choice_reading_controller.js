import { Controller } from "@hotwired/stimulus"

// Choices read under their tiles (the class choices, the fighting style and the weapon masteries): the option hovered,
// focused or just picked is read in the box under them (all are in the page, one shown: the box keeps its height),
// and, when the group counts what it picks, its count follows the boxes, in red beyond what is allowed. The server
// checks it again
export default class extends Controller {
  static targets = ["count", "reading"]
  static values = { allowed: Number }

  read({ currentTarget: tile }) {
    this.readingTargets.forEach((reading) => {
      reading.dataset.shown = String(reading.dataset.option === tile.dataset.option)
    })
  }

  picked({ target: box }) {
    const tile = box.closest("[data-option]")
    if (tile) this.read({ currentTarget: tile })
    if (!this.hasCountTarget) return

    const pickedCount = this.element.querySelectorAll("input:checked").length
    this.countTarget.querySelector("[data-picked]").textContent = pickedCount
    this.countTarget.toggleAttribute("data-invalid", pickedCount > this.allowedValue)
  }
}
