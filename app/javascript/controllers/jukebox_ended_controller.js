import { Controller } from "@hotwired/stimulus"
import { musicTime } from "jukebox_sound"

// Marks « En cours » once a track played without its loop has ended, again after each morphing, which takes the mark off
const CHECK_MILLISECONDS = 250

export default class extends Controller {
  connect() {
    this.check()
    this.timer = setInterval(() => this.check(), CHECK_MILLISECONDS)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  check() {
    this.element.toggleAttribute("data-ended", musicTime()?.ended === true)
  }
}
