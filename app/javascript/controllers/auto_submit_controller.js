import { Controller } from "@hotwired/stimulus"

// Sends its form as soon as one of its fields changes, without a submit button
// (the language of the display settings). The row description tells the user beforehand.
// submitAfterPause: a number changed by its « − » and « + » (number_stepper_controller.js sends input, not change)
// is sent a moment after the last click, once; text being typed is left alone, it is sent when the field is left
export default class extends Controller {
  static pauseBeforeSending = 600

  disconnect() {
    clearTimeout(this.pendingSubmit)
  }

  submit() {
    clearTimeout(this.pendingSubmit)
    this.element.requestSubmit()
  }

  submitAfterPause(event) {
    if (event.target.type !== "number") return

    clearTimeout(this.pendingSubmit)
    this.pendingSubmit = setTimeout(() => this.submit(), this.constructor.pauseBeforeSending)
  }
}
