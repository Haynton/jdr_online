import { Controller } from "@hotwired/stimulus"

// The numbers of the band of the hero, on top of the creation of a character: those the page works out while the
// player types (the hit points once the Constitution is placed, the initiative...) are sent by
// character_sheet_controller.js, which lives in the form of the step, outside the band. A number it does not send stays
// as the server wrote it
export default class extends Controller {
  static targets = ["number"]

  show({ detail: { values } }) {
    this.numberTargets.forEach((number) => {
      if (number.dataset.key in values) number.textContent = values[number.dataset.key]
    })
  }
}
