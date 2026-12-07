import { Controller } from "@hotwired/stimulus"
import { playDiceLandings } from "dice_sound"
import { diceAnimationTurnedOn } from "dice_animation"

// The card of a roll (shared/_dice_roll_card): while its dice spin, their faces change through numbers drawn here for
// show only, less and less often as the dice slow down, each new number fading in from a little smaller (decision of
// 28 November: a number flattened then opened again looked odd while the die turned);
// then they stop on the faces the server gave (data-final), the total shows, and the card fades away, unless it stays
// (the error pages). Each die sounds as it lands (dice_sound.js), when the card has a sound. A device that asks
// for less motion sees the result at once, with a single sound. A player who turned « Animation des dés » off sees no
// card at all (the panel and the chat say the result); the error pages keep theirs, part of the page. A roll missed
// while the connection was down and caught up (data-caught-up, table_stream_source.js) shows its result, silent
const FIRST_FACE_DELAY = 40
const FACE_DELAY_GROWTH = 1.3
const FACE_CHANGE_DURATION = 110
const SHOWN_AFTER_SETTLING = 2200
const FADE_DURATION = 500
// When a die first lands, as a share of its fall (application.css, keyframes dice-drop): its knocks follow from there
const LANDING_SHARE = 0.5
const FALL_DURATION = 1100

export default class extends Controller {
  static targets = ["face", "die"]
  static values = { sides: Number, stays: Boolean, settleAfter: Number, soundUrl: String }

  connect() {
    if (!this.staysValue && !diceAnimationTurnedOn()) {
      this.element.remove()
      return
    }

    if (this.element.hasAttribute("data-caught-up")) {
      this.settle()
    } else if (this.prefersLessMotion) {
      this.playSound([{ after: 0 }])
      this.settle()
    } else {
      this.playSound(this.landings())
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
      this.faceTargets.forEach((face) => this.showOnFace(face, this.anyFace()))
      this.changeFacesUntil(stopTime, delay * FACE_DELAY_GROWTH)
    }, delay)
  }

  settle() {
    clearTimeout(this.faceTimer)
    this.faceTargets.forEach((face) => this.showOnFace(face, face.dataset.final))
    this.element.dataset.settled = ""
    this.dispatch("settled")
    if (this.staysValue) return

    this.leaveTimer = setTimeout(() => this.leave(), SHOWN_AFTER_SETTLING)
  }

  leave() {
    this.element.dataset.leaving = ""
    this.removeTimer = setTimeout(() => this.element.remove(), FADE_DURATION)
  }

  // The number and its engraving (the texts of the face) change together, the new number fading in
  showOnFace(face, number) {
    face.querySelectorAll("text").forEach((text) => { text.textContent = number })
    if (this.prefersLessMotion) return

    face.animate([{ transform: "scale(0.85)", opacity: 0.3 }, { transform: "scale(1)", opacity: 1 }],
      { duration: FACE_CHANGE_DURATION, easing: "ease-out" })
  }

  landings() {
    return this.dieTargets.map((die) => ({ after: Number(die.dataset.delay) + (LANDING_SHARE * FALL_DURATION) }))
  }

  playSound(landings) {
    if (this.soundUrlValue) playDiceLandings(this.soundUrlValue, landings)
  }

  anyFace() {
    return Math.floor(Math.random() * this.sidesValue) + 1
  }

  get prefersLessMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
