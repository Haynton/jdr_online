import { Controller } from "@hotwired/stimulus"

// The band of the steps of the creation of a table floats over the content without a background of its own: once
// the content scrolls under it, it gets a blur (data-scrolled), so that the text under it no longer mixes with the
// steps. Back at the top, the cover shows through again
export default class extends Controller {
  static targets = ["band", "content"]

  connect() {
    this.update()
  }

  update() {
    this.bandTarget.toggleAttribute("data-scrolled", this.contentTarget.scrollTop > 0)
  }
}
