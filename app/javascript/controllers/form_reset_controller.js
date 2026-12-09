import { Controller } from "@hotwired/stimulus"

// A form emptied once its answer came back well (turbo:submit-end), ready for the next number
export default class extends Controller {
  reset(event) {
    if (event.detail.success) this.element.reset()
  }
}
