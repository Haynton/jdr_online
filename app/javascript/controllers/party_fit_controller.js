import { Controller } from "@hotwired/stimulus"

// One side of the fighters around the card in the middle of the game room (game_rooms/_story_party), on a screen too
// narrow for all of them (decision of Anthony, 4 December): those nearest the card stay, the others are put away from
// the far end, one by one, until the rest fits, and « +N » takes their place; clicked, it opens the window of all the
// fighters in the middle of the screen (game_rooms/_fighters_window, fighters_window_controller.js; decision of
// Anthony, 5 December, instead of a small list above it). The one nearest the card stays while it fits beside « +N »; on a screen too narrow
// even for that, « +N » alone. Worked out again whenever the strip changes width (the width of the screen, the chat
// shown); the server sends the strip again at each turn. The room is watched too: a strip as wide as its content (the
// game master's) keeps its width when the screen widens
export default class extends Controller {
  static targets = ["list", "more", "moreButton"]
  static values = { keep: String, moreLabel: String }

  connect() {
    this.strip = this.element.closest("#game-room-combat-strip") ?? this.element
    this.observer = new ResizeObserver(() => this.fitIfWider())
    this.observer.observe(this.strip)
    if (this.strip.parentElement) this.observer.observe(this.strip.parentElement)
    this.fit()
  }

  disconnect() {
    this.observer?.disconnect()
  }

  fitIfWider() {
    if (this.measuredWidths === this.fittedWidths) return

    this.fit()
  }

  get measuredWidths() {
    return `${this.strip.clientWidth}/${this.strip.parentElement?.clientWidth}`
  }

  fit() {
    if (!this.hasListTarget) return

    this.fittedWidths = this.measuredWidths
    this.showEveryPlace()
    if (this.fits) return

    this.moreTarget.hidden = false
    this.putAwayUntilItFits()
    this.moreButtonTarget.textContent = `+${this.hiddenPlaces.length}`
    this.moreButtonTarget.setAttribute("aria-label", this.moreLabelValue.replace("__COUNT__", this.hiddenPlaces.length))
  }

  showEveryPlace() {
    this.places.forEach((place) => { place.hidden = false })
    if (this.hasMoreTarget) this.moreTarget.hidden = true
  }

  // From the far end of the side: the start of the list on the left of the card, its end on the right. The fighter
  // whose turn it is never goes behind « +N »
  putAwayUntilItFits() {
    const places = (this.keepValue === "end" ? this.places : this.places.reverse())
      .filter((place) => !("plays" in place.dataset))
    places.find((place) => {
      place.hidden = true
      return this.fits
    })
  }

  get hiddenPlaces() {
    return this.places.filter((place) => place.hidden)
  }

  get places() {
    return [...this.listTarget.querySelectorAll(":scope > li[data-side]")]
  }

  // By where the last place shown stands in the layout (offsetLeft: the list is relative), never by its scroll width,
  // which the places sliding to their new places widen for a moment (the strip sent again during a drag: everything
  // went behind « +N »)
  get fits() {
    const shown = [...this.listTarget.children].filter((child) => !child.hidden)
    const last = shown.at(-1)
    return !last || last.offsetLeft + last.offsetWidth <= this.listTarget.clientWidth
  }
}
