import { Controller } from "@hotwired/stimulus"

// What plays once in the page (the dice of shared/_dice_roll_card): kept in a <template>, put in the page when it
// comes into sight, and again at each replay
const SHARE_IN_SIGHT = 0.5

export default class extends Controller {
  static targets = ["template", "stage"]

  connect() {
    this.observer = new IntersectionObserver((entries) => this.playOnceSeen(entries), { threshold: SHARE_IN_SIGHT })
    this.observer.observe(this.stageTarget)
  }

  disconnect() {
    this.observer.disconnect()
  }

  playOnceSeen(entries) {
    if (!entries.some((entry) => entry.isIntersecting)) return

    this.observer.disconnect()
    this.play()
  }

  // At a replay, only what moves inside plays again: the card itself stays where it was, without its entrance
  play() {
    const replaying = this.stageTarget.childElementCount > 0
    const copy = this.templateTarget.content.cloneNode(true)
    if (replaying) copy.firstElementChild.style.animation = "none"
    this.stageTarget.replaceChildren(copy)
  }
}
