import { Controller } from "@hotwired/stimulus"

// A field of an amount and a few common amounts beside it (the experience points of game_rooms/_experience): a
// common amount fills the field, and stays pressed while the field holds it, typed or picked. An amount under 1 (the
// field emptied, a 0 typed) marks the field in error and greys out the buttons that send it (submit), instead of the
// bubble of the browser, out of the colours of the site (Anthony's report, 6 December): the server refuses it anyway
export default class extends Controller {
  static targets = ["input", "choice", "submit"]

  connect() {
    this.sync()
  }

  pick(event) {
    this.inputTarget.value = event.params.amount
    this.sync()
  }

  sync() {
    const amount = Number(this.inputTarget.value)
    this.choiceTargets.forEach((choice) => {
      choice.setAttribute("aria-pressed", String(Number(choice.dataset.amountChoiceAmountParam) === amount))
    })
    this.markValidity(Number.isInteger(amount) && amount >= 1)
  }

  markValidity(valid) {
    // "true" written out: the variants aria-invalid: of Tailwind look for it
    if (valid) this.inputTarget.removeAttribute("aria-invalid")
    else this.inputTarget.setAttribute("aria-invalid", "true")
    this.submitTargets.forEach((button) => { button.disabled = !valid })
  }
}
