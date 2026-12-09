import { Controller } from "@hotwired/stimulus"
import { musicTime } from "jukebox_sound"

// Marks « En cours » once a track played without its loop has ended. A morphing keeps the mark, then checks it again
const CHECK_MILLISECONDS = 250

export default class extends Controller {
  connect() {
    this.check()
    this.timer = setInterval(() => this.check(), CHECK_MILLISECONDS)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  keepEndedMark(event) {
    if (event.target === this.element && event.detail.attributeName === "data-ended") event.preventDefault()
  }

  checkAfterMorph(event) {
    if (event.target === this.element) this.check()
  }

  check() {
    this.element.toggleAttribute("data-ended", musicTime()?.ended === true)
  }
}
