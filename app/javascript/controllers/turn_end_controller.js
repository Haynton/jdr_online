import { Controller } from "@hotwired/stimulus"

// « Fin de tour » in the panel of the turn of a player (decisions of 3 December): the confirmation window asks first only
// while a block of the panel still has something to use (data-turn-left: the moves now, the actions later). Set on the
// form as it is sent, before Turbo reads it (Turbo listens on the document, after this form)
export default class extends Controller {
  static values = { question: String }

  askIfSomethingIsLeft(event) {
    const form = event.target
    if (this.element.querySelector("[data-turn-left]")) form.dataset.turboConfirm = this.questionValue
    else delete form.dataset.turboConfirm
  }
}
