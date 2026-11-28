import { Controller } from "@hotwired/stimulus"

// The card of a roll in the game room (game_rooms/_dice_roll_animation): while its dice spin, their faces change
// through numbers drawn here for show only, less and less often as the dice slow down, then they stop on the faces
// the server rolled (data-final), the total shows, and the card fades away. A device that asks for less motion sees
// the result at once
const SPIN_DURATION = 1100
const FIRST_FACE_DELAY = 40
const FACE_DELAY_GROWTH = 1.3
const SHOWN_AFTER_SETTLING = 2200
const FADE_DURATION = 500

export default class extends Controller {
  static targets = ["face"]
  static values = { sides: Number }

  connect() {
    if (this.prefersLessMotion) {
      this.settle()
    } else {
      this.changeFacesUntil(performance.now() + SPIN_DURATION, FIRST_FACE_DELAY)
      this.settleTimer = setTimeout(() => this.settle(), SPIN_DURATION)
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
