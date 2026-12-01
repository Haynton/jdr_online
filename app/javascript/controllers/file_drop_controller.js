import { Controller } from "@hotwired/stimulus"

// A form that sends its file as soon as it is chosen or dropped on its frame (shared/_image_upload, whose
// image_drop_controller.js puts a dropped file in the field): no button to press. While it is sent, its message says
// it (sendingLabel). Without JavaScript, the field and the submit button of the form remain
export default class extends Controller {
  static targets = ["input", "status", "submit"]
  static values = { sendingLabel: String }

  connect() {
    this.hideSubmit()
  }

  // Also after a refresh by morphing (the picture sent comes back with the page), which puts back the page as the
  // server drew it without connecting again
  hideSubmit() {
    if (this.hasSubmitTarget) this.submitTarget.hidden = true
  }

  send() {
    if (!this.inputTarget.files.length) return

    if (this.hasStatusTarget) this.statusTarget.textContent = this.sendingLabelValue
    this.inputTarget.form.requestSubmit()
  }
}
