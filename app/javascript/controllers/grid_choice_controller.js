import { Controller } from "@hotwired/stimulus"

// A list picked in a table of two axes (character_sheets/fields/_grid_choice: the alignment, its order and its
// morals): each tile is a radio button of the list itself, sent with the form; once one is picked, its meaning shows
export default class extends Controller {
  static targets = ["meaning"]

  show(event) {
    if (event.target.type !== "radio") return

    const option = event.target.value
    this.meaningTargets.forEach((meaning) => meaning.toggleAttribute("data-shown", meaning.dataset.option === option))
  }
}
