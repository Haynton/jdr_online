import { Controller } from "@hotwired/stimulus"

// A small window of the turn moved by its title (TurnWindowsHelper, mockup turn-bottom.html: « elle se déplace par
// son titre et garde sa place pour les ouvertures suivantes »): where it is let go is kept on the window
// (data-moved-to), which frame_dialog_controller.js#placeBeside reads at the next opening. Never under the cameras
// nor out of the screen; not on a phone, where it keeps the whole width above the card. « Grimoire » moves the same
// way, its big card following it (window-drag:moved), and so do the dice and the rules (game_rooms/_panel)
const WIDE_SCREEN = "(min-width: 768px)"
const TOP_RESERVE = 88
const SCREEN_MARGIN = 16

export default class extends Controller {
  static targets = ["handle"]

  start(event) {
    const handle = event.target.closest("[data-window-drag-target=handle]")
    if (!handle || event.button !== 0 || event.target.closest("button, a, input")) return
    if (!window.matchMedia(WIDE_SCREEN).matches) return

    const box = this.element.getBoundingClientRect()
    this.grab = { pointerX: event.clientX - box.left, pointerY: event.clientY - box.top }
    handle.setPointerCapture(event.pointerId)
    handle.addEventListener("pointermove", this.move)
    handle.addEventListener("pointerup", this.stop, { once: true })
    handle.addEventListener("pointercancel", this.stop, { once: true })
    event.preventDefault()
  }

  move = (event) => {
    const left = this.within(event.clientX - this.grab.pointerX, SCREEN_MARGIN,
                             window.innerWidth - this.element.offsetWidth - SCREEN_MARGIN)
    const top = this.within(event.clientY - this.grab.pointerY, TOP_RESERVE,
                            window.innerHeight - this.element.offsetHeight - SCREEN_MARGIN)
    this.element.dataset.movedTo = `${left},${top}`
    Object.assign(this.element.style, { left: `${left}px`, top: `${top}px`, bottom: "auto", translate: "none" })
    this.dispatch("moved")
  }

  stop = (event) => {
    event.currentTarget.removeEventListener("pointermove", this.move)
  }

  within(value, lowest, highest) {
    return Math.round(Math.min(Math.max(value, lowest), highest))
  }
}
