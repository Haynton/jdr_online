import { Controller } from "@hotwired/stimulus"

// One side of the fighters around the card in the middle of the game room (game_rooms/_story_party), on a screen too
// narrow for all of them (decision of Anthony, 4 December): those nearest the card stay, the others are put away from
// the far end, one by one, until the rest fits, and « +N » takes their place; clicked, it lists them above it, in
// their order, faded as they were. The one nearest the card stays while it fits beside « +N »; on a screen too narrow
// even for that, « +N » alone. Worked out again whenever the strip changes width (the width of the screen, the chat
// shown); the server sends the strip again at each turn
export default class extends Controller {
  static targets = ["list", "more", "moreButton", "separator", "separatorLabel", "popover", "popoverList"]
  static values = { keep: String, moreLabel: String }

  connect() {
    this.strip = this.element.closest("#game-room-combat-strip") ?? this.element
    this.observer = new ResizeObserver(() => this.fitIfWider())
    this.observer.observe(this.strip)
    this.fit()
  }

  disconnect() {
    this.observer?.disconnect()
  }

  fitIfWider() {
    if (this.strip.clientWidth === this.fittedWidth) return

    this.fit()
  }

  fit() {
    if (!this.hasListTarget) return

    this.fittedWidth = this.strip.clientWidth
    this.close()
    this.showEveryPlace()
    if (this.fits) return

    this.moreTarget.hidden = false
    this.putAwayUntilItFits()
    this.moreButtonTarget.textContent = `+${this.hiddenPlaces.length}`
    this.moreButtonTarget.setAttribute("aria-label", this.moreLabelValue.replace("__COUNT__", this.hiddenPlaces.length))
  }

  showEveryPlace() {
    this.places.forEach((place) => { place.hidden = false })
    if (this.hasSeparatorTarget) this.separatorTarget.hidden = false
    if (this.hasMoreTarget) this.moreTarget.hidden = true
  }

  // From the far end of the side: the start of the list on the left of the card, its end on the right
  putAwayUntilItFits() {
    const places = this.keepValue === "end" ? this.places : this.places.reverse()
    places.find((place) => {
      place.hidden = true
      this.hideLonelySeparator()
      return this.fits
    })
  }

  // « Hors combat » alone at the end, once those after it are put away
  hideLonelySeparator() {
    if (!this.hasSeparatorTarget) return

    this.separatorTarget.hidden = this.placesAfter(this.separatorTarget).every((place) => place.hidden)
  }

  toggle() {
    if (this.popoverTarget.hidden) return this.open()

    this.close()
  }

  open() {
    this.popoverListTarget.replaceChildren(...this.hiddenRows())
    this.popoverTarget.hidden = false
    this.placePopover()
    this.moreButtonTarget.setAttribute("aria-expanded", "true")
  }

  close() {
    if (!this.hasPopoverTarget || this.popoverTarget.hidden) return

    this.popoverTarget.hidden = true
    this.moreButtonTarget.setAttribute("aria-expanded", "false")
  }

  closeWithEscape(event) {
    if (!this.hasPopoverTarget || this.popoverTarget.hidden) return

    event.preventDefault()
    this.close()
    this.moreButtonTarget.focus()
  }

  closeOutside({ target }) {
    if (!target.isConnected || this.element.contains(target)) return

    this.close()
  }

  // Above « +N », toward the card, kept inside the side
  placePopover() {
    const side = this.element.getBoundingClientRect()
    const button = this.moreButtonTarget.getBoundingClientRect()
    const { style } = this.popoverTarget
    if (this.keepValue === "end") {
      style.left = `${Math.max(0, button.left - side.left)}px`
      style.right = ""
    } else {
      style.right = `${Math.max(0, side.right - button.right)}px`
      style.left = ""
    }
  }

  // A row per fighter put away: a copy of their portrait (without its ids and its actions) and their name; the
  // separator as a small title
  hiddenRows() {
    return this.hiddenElements.map((element) => {
      if (this.hasSeparatorTarget && element === this.separatorTarget) {
        return this.titleRow(this.separatorLabelTarget.textContent)
      }

      return this.fighterRow(element)
    })
  }

  fighterRow(place) {
    const portrait = place.querySelector("[data-group-key]")
    const picture = portrait.firstElementChild.cloneNode(true)
    picture.querySelectorAll("[id]").forEach((element) => element.removeAttribute("id"))
    const row = document.createElement("li")
    row.className = "flex items-center gap-3 p-1"
    row.classList.toggle("opacity-60", place.hasAttribute("data-faded"))
    const name = document.createElement("span")
    name.className = "min-w-0 truncate text-sm font-medium text-ink"
    name.textContent = portrait.title
    row.append(picture, name)
    return row
  }

  titleRow(text) {
    const row = document.createElement("li")
    row.className = "px-1.5 pt-2 pb-1 text-[10px] font-semibold tracking-wider text-muted uppercase"
    row.textContent = text
    return row
  }

  placesAfter(element) {
    return this.places.filter((place) => element.compareDocumentPosition(place) & Node.DOCUMENT_POSITION_FOLLOWING)
  }

  get hiddenElements() {
    return [...this.listTarget.children].filter((element) => element.hidden && element !== this.moreTarget)
  }

  get hiddenPlaces() {
    return this.places.filter((place) => place.hidden)
  }

  get places() {
    return [...this.listTarget.querySelectorAll(":scope > li[data-side]")]
  }

  get fits() {
    return this.listTarget.scrollWidth <= this.listTarget.clientWidth
  }
}
