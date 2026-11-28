import { Controller } from "@hotwired/stimulus"

// The card of a roll (shared/_dice_roll_card): while its dice spin, their faces change through numbers drawn here for
// show only, less and less often as the dice slow down, then they stop on the faces the server gave (data-final), the
// total shows, and the card fades away, unless it stays (the error pages). A device that asks for less motion sees
// the result at once
const FIRST_FACE_DELAY = 40
const FACE_DELAY_GROWTH = 1.3
const SHOWN_AFTER_SETTLING = 2200
const FADE_DURATION = 500

export default class extends Controller {
  static targets = ["face"]
  static values = { sides: Number, stays: Boolean, settleAfter: Number }

  connect() {
    if (this.prefersLessMotion) {
      this.settle()
    } else {
      this.changeFacesUntil(performance.now() + this.settleAfterValue, FIRST_FACE_DELAY)
      this.settleTimer = setTimeout(() => this.settle(), this.settleAfterValue)
    }
  }

  disconnect() {
    clearTimeout(this.faceTimer)
    clearTimeout(this.settleTimer)
    clearTimeout(this.leaveTimer)
    clearTimeout(this.removeTimer)
  }

  changeFacesUntil(stopTime, delay) {
    if (performance.now() + delay >= stopTime) return

    this.faceTimer = setTimeout(() => {
      this.faceTargets.forEach((face) => { face.textContent = this.anyFace() })
      this.changeFacesUntil(stopTime, delay * FACE_DELAY_GROWTH)
    }, delay)
  }

  settle() {
    clearTimeout(this.faceTimer)
    this.faceTargets.forEach((face) => { face.textContent = face.dataset.final })
    this.element.dataset.settled = ""
    if (this.staysValue) return

    this.leaveTimer = setTimeout(() => this.leave(), SHOWN_AFTER_SETTLING)
  }

  leave() {
    this.element.dataset.leaving = ""
    this.removeTimer = setTimeout(() => this.element.remove(), FADE_DURATION)
  }

  anyFace() {
    return Math.floor(Math.random() * this.sidesValue) + 1
  }

  get prefersLessMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
