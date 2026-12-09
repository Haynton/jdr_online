import { Controller } from "@hotwired/stimulus"

// What the table asks of a player (game_rooms/_roll_request_prompt, _initiative_prompt, _reaction_prompt): open as
// soon as it is on the page, kept open until the player answers (Escape does nothing), then closed by « Fermer ».
// Floating, not modal (a reaction, game_rooms/_reaction_card: the board stays in use): in the middle of the screen
// (Anthony, 9 December), or where its head moved it (window_drag_controller.js)
const SCREEN_MARGIN = 16
// Never over the islands of the top of the room (the cameras, « Paramètres »), as the small windows of the turn
const TOP_RESERVE = 88
// The window the game master's card stepped aside for (« Attaquer »): kept while the strip around it is sent again
let asideFor = null

export default class extends Controller {
  static values = { awaited: Boolean, floating: Boolean, aside: String }

  connect() {
    // Back then Forward: Turbo shows its copy of the page, the window marked open but no longer modal
    if (this.element.open) this.element.removeAttribute("open")
    this.comeBack = () => this.backFromAside()
    this.asideWindow()?.addEventListener("close", this.comeBack)
    if (this.steppedAside() && this.asideWindow()?.open) return

    if (this.asideValue) asideFor = null
    this.open()
  }

  disconnect() {
    this.asideWindow()?.removeEventListener("close", this.comeBack)
  }

  open() {
    if (!this.floatingValue) {
      this.element.showModal()
      this.element.focus()
      return
    }

    this.element.show()
    this.place()
    this.element.focus({ preventScroll: true })
  }

  // In the middle of the screen, under the islands of its top; once moved, where it was let go
  place() {
    if (!this.floatingValue || !this.element.open || this.element.dataset.movedTo) return

    const maxHeight = window.innerHeight - TOP_RESERVE - SCREEN_MARGIN
    this.element.style.maxHeight = `${maxHeight}px`
    const width = this.element.offsetWidth
    const height = this.element.offsetHeight
    Object.assign(this.element.style, {
      left: `${Math.max((window.innerWidth - width) / 2, 0)}px`,
      top: `${Math.max((window.innerHeight - height) / 2, TOP_RESERVE)}px`
    })
  }

  cancel(event) {
    if (this.awaitedValue) event.preventDefault()
  }

  // Chrome closes it anyway on Escape while the page has had no click or key since it opened: it opens again while
  // the roll waits
  reopen() {
    if (!this.element.isConnected || !this.awaitedValue || this.steppedAside()) return

    this.open()
  }

  // Out of the way of the window its answer opens, back once that one closes if nothing answered it
  stepAside() {
    asideFor = this.asideValue
    this.element.close()
  }

  backFromAside() {
    if (!this.steppedAside()) return

    asideFor = null
    this.reopen()
  }

  steppedAside() {
    return Boolean(this.asideValue) && asideFor === this.asideValue
  }

  asideWindow() {
    return this.asideValue ? document.querySelector(this.asideValue) : null
  }

  close() {
    this.awaitedValue = false
    this.element.close()
    this.element.remove()
  }
}
