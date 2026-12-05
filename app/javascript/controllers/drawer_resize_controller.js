import { Controller } from "@hotwired/stimulus"

// A drawer at the bottom of a phone screen (the panel of the map editor of the room), grown or lowered by its handle
// (Anthony, 5 December: « il faudrait pouvoir abaisser ou agrandir le panneau »): dragged, with the arrows of the
// keyboard, or touched without moving, which grows it as high as it goes, then brings it back. Never higher than
// under the element named by ceiling (the bar of the editor), never lower than minimum
export default class extends Controller {
  static values = { ceiling: String, minimum: { type: Number, default: 160 } }

  grab(event) {
    event.preventDefault()
    event.currentTarget.setPointerCapture(event.pointerId)
    this.startY = event.clientY
    this.startHeight = this.height()
    this.hasMoved = false
  }

  drag(event) {
    if (this.startY === undefined) return

    const moved = this.startY - event.clientY
    if (Math.abs(moved) > 4) this.hasMoved = true
    if (this.hasMoved) this.setHeight(this.startHeight + moved)
  }

  release() {
    if (this.startY === undefined) return

    this.startY = undefined
    if (!this.hasMoved) this.toggleHighest()
  }

  nudge(event) {
    const steps = { ArrowUp: 48, ArrowDown: -48 }
    if (!(event.key in steps)) return

    event.preventDefault()
    this.setHeight(this.height() + steps[event.key])
  }

  toggleHighest() {
    if (this.height() < this.highest() - 8) return this.setHeight(this.highest())

    this.element.style.removeProperty("--drawer-height")
  }

  setHeight(height) {
    const kept = Math.min(Math.max(height, this.minimumValue), this.highest())
    this.element.style.setProperty("--drawer-height", `${Math.round(kept)}px`)
  }

  height() {
    return this.element.getBoundingClientRect().height
  }

  // Its bottom stays where it is: it grows upwards, up to 8 px under the ceiling
  highest() {
    const ceiling = document.querySelector(this.ceilingValue)
    const ceilingBottom = ceiling ? ceiling.getBoundingClientRect().bottom : 0
    return this.element.getBoundingClientRect().bottom - ceilingBottom - 8
  }
}
