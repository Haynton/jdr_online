import { Controller } from "@hotwired/stimulus"

// A group of class choices (game_tables/character_steps/_class_choices): the option hovered, focused or just picked is
// read under the tiles (all are in the page, one shown: the box keeps its height), and the count of the options
// picked follows the boxes, in red beyond what the level allows. The server checks it again
// (CharacterClassChoicesValidator)
export default class extends Controller {
  static targets = ["count", "reading"]
  static values = { allowed: Number }

  read({ currentTarget: tile }) {
    this.readingTargets.forEach((reading) => {
      reading.dataset.shown = String(reading.dataset.option === tile.dataset.option)
    })
  }

  picked({ target: box }) {
    const tile = box.closest("label")
    if (tile) this.read({ currentTarget: tile })

    const pickedCount = this.element.querySelectorAll("input:checked").length
    this.countTarget.querySelector("[data-picked]").textContent = pickedCount
    this.countTarget.toggleAttribute("data-invalid", pickedCount > this.allowedValue)
  }
}
