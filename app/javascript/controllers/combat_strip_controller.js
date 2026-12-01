import { Controller } from "@hotwired/stimulus"

// The strip of the fighters of the game room (game_rooms/_combat_strip): « Lancer le tour par tour » asks whether the
// table rolls its initiative, then opens the preparation; « Prêt » begins the turns (in the order of initiative, or
// the one of the strip without a roll), which the game master may reorder (saved at once); « Fin du tour par tour »
// brings everyone back without an order. A portrait opens its quick sheet above the strip (one at a time; Escape or a
// click elsewhere closes it), « Tour suivant » moves the gold ring to the next place and counts the rounds. The hit
// points of a fighter, changed on its card (fighter_card_controller.js), redraw the ring of its portrait, and a
// condition is added to a card from the window of the conditions. The order of initiative comes from the rolls of the
// panel « Dés »: after each one, the server sends the new ranks to the game master (ranksTargetConnected), which
// « Prêt » sorts by; an order already begun is never shuffled. The rest is not saved, nothing reaches the others: it
// all stays in this page
const SLIDE_DURATION = 450
const DRAG_SLIDE_DURATION = 200
const SHUFFLE_DURATION = 900
const SHOWN_BEFORE_FADING = 3000
const FADE_DURATION = 600
const FIRST_SHUFFLE_DELAY = 40
const SHUFFLE_DELAY_GROWTH = 1.2

// Where each portrait stood before the server sent the strip again: the new strip slides them from there
let positionsBeforeSwap = null

export default class extends Controller {
  static targets = [
    "portrait", "sheet", "ring", "round", "order", "startButton", "startDialog", "preparationButtons", "fightButtons",
    "conditionChip", "conditionsDialog", "conditionsTitle", "ranks"
  ]
  static values = {
    roundText: String, conditionsTitle: String, waitingOne: String, waitingOther: String, rolled: String,
    preparing: String, reorderable: Boolean, portraitLabel: String,
    state: String, withRolls: Boolean, initiativeSides: Number, freshRolls: String, orderUrl: String, round: Number
  }

  connect() {
    this.round = this.roundValue
    this.reopenRememberedSheet()
    if (this.stateValue === "preparing") this.showPreparation()
    if (this.stateValue === "running") this.showTheTurns()
    if (this.freshRollsValue) this.showTheRolls()
    this.slideFromNotedPositions()
  }

  notePositions(event) {
    if (event.target.getAttribute("target") !== this.element.id) return

    positionsBeforeSwap = new Map(this.portraitTargets.map((portrait) => {
      return [portrait.dataset.groupKey, portrait.getBoundingClientRect().left]
    }))
  }

  // Each portrait set back where it stood, then slid to its new place (the order of the rolls)
  slideFromNotedPositions() {
    const positions = positionsBeforeSwap
    positionsBeforeSwap = null
    if (!positions || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    this.portraitTargets.forEach((portrait) => {
      const before = positions.get(portrait.dataset.groupKey)
      if (before === undefined) return

      this.slidePlace(portrait.closest("li"), before - portrait.getBoundingClientRect().left, SLIDE_DURATION)
    })
  }

  // A place set back by its shift, then slid to where it stands
  slidePlace(place, shift, duration) {
    if (shift === 0) return

    place.animate([{ transform: `translateX(${shift}px)` }, { transform: "none" }],
      { duration, easing: "cubic-bezier(0.2, 0.8, 0.2, 1)" })
  }

  disconnect() {
    this.shuffleTimers?.forEach((timer) => clearTimeout(timer))
  }

  // Once, right after the rolls (of the creatures, of the players, or of reinforcements, by their keys): the strip is
  // sent again by the server with freshRolls, a reload never plays it. Once the turns run, the result of a
  // reinforcement shows a few seconds, then fades away (the game master no longer needs the rolls)
  showTheRolls() {
    const sides = { players: ["li[data-side=player]"], creatures: ["li:not([data-side=player])"] }
    const places = sides[this.freshRollsValue] ?? this.freshRollsValue.split(" ").map((key) => `li:has([data-group-key="${key}"])`)
    const marks = [...this.orderTarget.querySelectorAll(places.map((place) => `${place} [data-initiative-mark]`).join(", "))]
    this.shuffleInitiatives(marks)
    if (this.stateValue === "running") this.fadeAwayAfterShowing(marks)
  }

  fadeAwayAfterShowing(marks) {
    this.shuffleTimers ??= []
    const shownFor = (this.motionReduced() ? 0 : SHUFFLE_DURATION) + SHOWN_BEFORE_FADING
    this.shuffleTimers.push(setTimeout(() => marks.forEach((mark) => this.fadeAway(mark)), shownFor))
  }

  // The mark goes, and the portrait says its name alone again
  fadeAway(mark) {
    const portrait = mark.closest("[data-combat-strip-target=portrait]")
    const forget = () => {
      mark.remove()
      if (!portrait?.dataset.fighterName) return

      portrait.setAttribute("aria-label", portrait.dataset.fighterName)
      portrait.title = portrait.dataset.fighterName
    }
    if (this.motionReduced()) return forget()

    mark.animate([{ opacity: 1 }, { opacity: 0 }], { duration: FADE_DURATION }).finished.then(forget, forget)
  }

  motionReduced() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }

  // Numbers of the die drawn faster then slower, before the result rolled by the server (also for a reinforcement)
  shuffleInitiatives(marks) {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    this.shuffleTimers ??= []
    const stopTime = performance.now() + SHUFFLE_DURATION
    marks.forEach((mark) => this.shuffle(mark, stopTime, FIRST_SHUFFLE_DELAY))
  }

  shuffle(mark, stopTime, delay) {
    if (performance.now() + delay >= stopTime) {
      mark.textContent = mark.dataset.final
      return
    }

    mark.textContent = Math.floor(Math.random() * this.initiativeSidesValue) + 1
    this.shuffleTimers.push(setTimeout(() => this.shuffle(mark, stopTime, delay * SHUFFLE_DELAY_GROWTH), delay))
  }

  // The quick sheet open stays open when the room is refreshed by the server (a player who levels up: Anthony's report
  // of 30 November), remembered for this tab (sessionStorage, one key per table); only a click elsewhere or Escape
  // close it
  reopenRememberedSheet() {
    const key = readSheetKey(this.sheetStorageKey)
    const portrait = key && this.portraitTargets.find((candidate) => candidate.dataset.groupKey === key)
    const sheet = key && this.sheetTargets.find((candidate) => candidate.dataset.groupKey === key)
    if (!portrait || !sheet) return

    sheet.hidden = false
    portrait.setAttribute("aria-expanded", "true")
  }

  get sheetStorageKey() {
    return `game_room_sheet:${window.location.pathname}`
  }

  // The ranks sent after a roll of initiative (replaced on the stream of the game master): each place takes its new
  // rank, each portrait the initiative it says to screen readers
  ranksTargetConnected(template) {
    const ranks = JSON.parse(template.dataset.ranks)
    this.portraitTargets.forEach((portrait) => {
      const rank = ranks[portrait.dataset.groupKey]
      if (!rank) return

      portrait.closest("li").dataset.initiativeRank = rank.rank
      if (!portrait.dataset.fighterName) return

      const name = portrait.dataset.fighterName
      const label = rank.initiative === null ? name
        : this.portraitLabelValue.replace("__NAME__", name).replace("__INITIATIVE__", rank.initiative)
      portrait.setAttribute("aria-label", label)
      portrait.title = label
    })
  }

  // « Lancer le tour par tour » first asks whether the whole table rolls its initiative; the window takes the focus
  askInitiative() {
    this.startDialogTarget.showModal()
    this.startDialogTarget.focus()
  }

  closeStartDialog() {
    this.startDialogTarget.close()
  }

  closeStartDialogOnBackdrop(event) {
    if (event.target === this.startDialogTarget) this.closeStartDialog()
  }

  // The preparation saved by the server: with a roll, the players faded until « Prêt »; without, the order is the one
  // of the strip, which the game master may change
  showPreparation() {
    this.withRolls = this.withRollsValue
    this.openPreparation()
    this.setReorderable(true)
    if (this.withRolls) return this.waitForThePlayers()

    this.roundTarget.textContent = this.preparingValue
    this.roundTarget.hidden = false
  }

  waitForThePlayers() {
    const players = this.orderTarget.querySelectorAll("li[data-awaited] [data-combat-strip-target=portrait]")
    players.forEach((portrait) => portrait.setAttribute("data-waiting", ""))
    this.showWaiting()
  }

  // The game master sets the board; the creatures join the strip, hidden from the players (data-preparing) until
  // « Prêt »
  openPreparation() {
    this.element.setAttribute("data-preparing", "")
    this.showCreatures()
    this.startButtonTarget.hidden = true
    this.preparationButtonsTarget.hidden = false
  }

  waitingCount() {
    return this.orderTarget.querySelectorAll("[data-waiting]").length
  }

  showWaiting() {
    const count = this.waitingCount()
    let text = this.rolledValue
    if (count === 1) text = this.waitingOneValue
    if (count > 1) text = this.waitingOtherValue.replace("__COUNT__", count)
    this.roundTarget.textContent = text
    this.roundTarget.hidden = false
  }

  // The turns saved by the server (after « Prêt »): the round, the one whose turn it is ringed in gold (data-current,
  // from the server) and brought into view; the game master may change the order
  showTheTurns() {
    this.setReorderable(true)
    this.roundTarget.textContent = this.roundTextValue.replace("__ROUND__", this.round)
    this.roundTarget.hidden = false
    if (this.hasStartButtonTarget) this.startButtonTarget.hidden = true
    if (this.hasFightButtonsTarget) this.fightButtonsTarget.hidden = false
    const current = this.portraitTargets.find((portrait) => portrait.hasAttribute("data-current"))
    if (current) this.showCurrent(current)
  }

  // Out of a fight, a player sees the players alone; the NPCs and the enemies join at the preparation
  showCreatures() {
    this.orderTarget.querySelectorAll("li:not([data-side=player])").forEach((place) => { place.hidden = false })
  }

  // During the turns (and from the preparation without a roll), the game master drags a place of the strip with the
  // mouse or a finger, or moves it with Alt and an arrow. A drag made by hand rather than the native drag and drop:
  // a portrait is a button, from which a browser starts no native drag
  setReorderable(reorderable) {
    this.reordering = reorderable && this.reorderableValue
    this.element.toggleAttribute("data-reordering", this.reordering)
  }

  pointerDown(event) {
    if (!this.reordering || event.button !== 0) return

    const place = event.target.closest("li[data-token-id]")
    if (!place) return

    this.pressed = { place, startX: event.clientX }
    this.followPointer = (moveEvent) => this.pointerMove(moveEvent)
    this.releasePointer = () => this.pointerUp()
    window.addEventListener("pointermove", this.followPointer)
    window.addEventListener("pointerup", this.releasePointer, { once: true })
  }

  // Past 6 px, the press becomes a drag: the place follows the pointer among the others, by their middle. The middles
  // are read in the layout (offsetLeft), never where a sliding place is drawn: it would flee from under the pointer
  pointerMove(event) {
    const { place, startX } = this.pressed
    if (!this.dragged) {
      if (Math.abs(event.clientX - startX) < 6) return

      this.dragged = place
      this.orderBefore = [...this.orderTarget.children]
      this.grabOffset = this.pointerX(startX) - this.middleOf(place)
      place.setAttribute("data-dragged", "")
    }
    const pointerX = this.pointerX(event.clientX)
    const others = [...this.orderTarget.querySelectorAll("li[data-token-id]")].filter((other) => other !== place)
    const next = others.find((other) => pointerX < this.middleOf(other)) ?? this.outOfFightStart()
    if (place.nextElementSibling !== next) {
      this.slideWhile(() => this.orderTarget.insertBefore(place, next), DRAG_SLIDE_DURATION)
    }
    place.style.transform = `translateX(${pointerX - this.grabOffset - this.middleOf(place)}px)`
  }

  // In the list (relative: its places are measured from it), scroll included
  pointerX(clientX) {
    return clientX - this.orderTarget.getBoundingClientRect().left + this.orderTarget.scrollLeft
  }

  // The first place after the fighters (the part out of the fight), where a dragged fighter stops; none: the end
  outOfFightStart() {
    return this.orderTarget.querySelector(":scope > li:not([data-token-id])")
  }

  middleOf(place) {
    return place.offsetLeft + place.offsetWidth / 2
  }

  // A change of the order, each place sliding from where it stood to its new place
  slideWhile(change, duration) {
    const places = [...this.orderTarget.children]
    const before = new Map(places.map((place) => [place, place.getBoundingClientRect().left]))
    change()
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    places.filter((place) => place !== this.dragged)
          .forEach((place) => this.slidePlace(place, before.get(place) - place.getBoundingClientRect().left, duration))
  }

  pointerUp() {
    window.removeEventListener("pointermove", this.followPointer)
    if (!this.dragged) return

    const place = this.dragged
    const shift = new DOMMatrix(getComputedStyle(place).transform).m41
    place.style.transform = ""
    place.removeAttribute("data-dragged")
    this.dragged = null
    this.slidePlace(place, shift, DRAG_SLIDE_DURATION)
    // The release ends the drag: it must not open the quick sheet of the portrait
    this.draggedJustNow = true
    setTimeout(() => { this.draggedJustNow = false }, 0)
    this.saveNewOrder()
  }

  moveWithKeys(event) {
    if (!this.reordering || !event.altKey || !["ArrowLeft", "ArrowRight"].includes(event.key)) return

    event.preventDefault()
    const place = event.currentTarget.closest("li[data-token-id]")
    const neighbour = event.key === "ArrowLeft" ? place?.previousElementSibling : place?.nextElementSibling
    if (!neighbour?.hasAttribute("data-token-id")) return

    this.orderBefore = [...this.orderTarget.children]

    this.slideWhile(() => {
      if (event.key === "ArrowLeft") neighbour.before(place)
      else neighbour.after(place)
    }, DRAG_SLIDE_DURATION)
    event.currentTarget.focus()
    this.saveNewOrder(event.currentTarget)
  }

  // The new order saved at once; refused by the server, the order before slides back
  async saveNewOrder(focused = null) {
    const changed = this.orderBefore.some((place, index) => this.orderTarget.children[index] !== place)
    if (!changed) return

    if (!(await this.saveOrder())) this.slideWhile(() => this.orderTarget.append(...this.orderBefore), SLIDE_DURATION)
    focused?.focus()
  }

  // The order of the fighters saved by the server; true once saved
  async saveOrder() {
    const body = new FormData()
    this.orderTarget.querySelectorAll("li[data-token-id]").forEach((place) => body.append("token_ids[]", place.dataset.tokenId))
    const response = await fetch(this.orderUrlValue, { method: "PATCH", body, headers: requestHeaders() }).catch(() => null)
    return response?.ok === true
  }

  toggleSheet(event) {
    if (this.draggedJustNow) return

    const key = event.currentTarget.dataset.groupKey
    const sheet = this.sheetTargets.find((candidate) => candidate.dataset.groupKey === key)
    const opening = sheet.hidden
    this.closeSheets()
    if (!opening) return

    sheet.hidden = false
    event.currentTarget.setAttribute("aria-expanded", "true")
    writeSheetKey(this.sheetStorageKey, key)
  }

  closeSheets() {
    if (this.hasConditionsDialogTarget && this.conditionsDialogTarget.open) return

    this.sheetTargets.forEach((sheet) => { sheet.hidden = true })
    writeSheetKey(this.sheetStorageKey, null)
    this.portraitTargets.forEach((portrait) => {
      if (portrait.hasAttribute("aria-expanded")) portrait.setAttribute("aria-expanded", "false")
    })
  }

  closeOnOutsideClick(event) {
    if (this.hasConditionsDialogTarget && this.conditionsDialogTarget.open) return
    // A condition just removed by this click is no longer in the page: not a click elsewhere
    if (!event.target.isConnected) return
    if (!this.element.contains(event.target)) this.closeSheets()
  }

  // On a narrow screen the portraits scroll: the one whose turn it is is brought into view, in the middle
  showCurrent(portrait) {
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    const list = portrait.closest("ol")
    const offset = portrait.getBoundingClientRect().left - list.getBoundingClientRect().left
    const left = list.scrollLeft + offset - (list.clientWidth - portrait.offsetWidth) / 2
    list.scrollTo({ left, behavior: reducedMotion ? "auto" : "smooth" })
  }

  // The hit points of a fighter changed on its card (fighter_card_controller.js, in a quick sheet or the panel
  // « Ma fiche »): the ring of its portrait shows what is left of them
  updateRing({ detail: { groupKey, percent } }) {
    const ring = this.ringTargets.find((candidate) => candidate.dataset.groupKey === groupKey)
    if (ring) ring.style.strokeDasharray = `${percent} 100`
  }

  // « Ajouter un état » on the card of a fighter: the window of the conditions, for that fighter; it takes the focus
  openConditions({ detail: { name, list, opener } }) {
    this.conditionsList = list
    this.conditionsOpener = opener
    this.conditionsTitleTarget.textContent = this.conditionsTitleValue.replace("__NAME__", name)
    this.conditionsDialogTarget.showModal()
    this.conditionsDialogTarget.focus()
  }

  // Under the button, in the order they were added
  pickCondition(event) {
    const chip = this.conditionChipTarget.content.firstElementChild.cloneNode(true)
    chip.textContent = event.params.label
    chip.title = event.params.description || ""
    this.conditionsList.append(chip)
    this.closeConditions()
  }

  closeConditions() {
    this.conditionsDialogTarget.close()
    this.conditionsOpener?.focus({ focusVisible: false })
  }

  // A click on the backdrop reaches the <dialog> itself; a click inside lands on its content
  closeConditionsOnBackdrop(event) {
    if (event.target === this.conditionsDialogTarget) this.closeConditions()
  }
}

// Storage can be blocked (private window): the sheet still opens, only the room forgets it
function readSheetKey(storageKey) {
  try {
    return sessionStorage.getItem(storageKey)
  } catch {
    return null
  }
}

function writeSheetKey(storageKey, key) {
  try {
    if (key) sessionStorage.setItem(storageKey, key)
    else sessionStorage.removeItem(storageKey)
  } catch {
    // Nothing to do: the room opens with no quick sheet next time
  }
}

function requestHeaders() {
  return { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content }
}
