import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { tableLanguageHeaders } from "table_language"
import { noteTheTurnStrip, moveTheTurnStrip, showingAtItsPlace } from "turn_strip_moves"
import { laidCopy } from "laid_copy"

// The strip of the fighters of the game room (game_rooms/_combat_strip): « Lancer le tour par tour » asks whether the
// table rolls its initiative, then opens the preparation; « Prêt » begins the turns (in the order of initiative, or
// the one of the strip without a roll), which the game master may reorder (saved at once); « Fin du tour par tour »
// brings everyone back without an order. A portrait opens its quick sheet above the strip (one at a time; Escape or a
// click elsewhere closes it), « Tour suivant » moves the gold ring to the next place and counts the rounds. The hit
// points of a fighter, changed on its card (fighter_card_controller.js), redraw the ring of its portrait, and a
// condition is added to a card from the window of the conditions. The turn by turn is saved by the server, which
// sends the strip again (TurnByTurns::StripSender); the conditions and the hit points of a creature stay in this page
const SLIDE_DURATION = 450
const DRAG_SLIDE_DURATION = 200
const SHUFFLE_DURATION = 900
const SHOWN_BEFORE_FADING = 3000
const FADE_DURATION = 600
const FIRST_SHUFFLE_DELAY = 40
const SHUFFLE_DELAY_GROWTH = 1.2
// A quick sheet keeps this much room under the top of the screen, and never gets shorter than MIN_SHEET_HEIGHT
const SHEET_TOP_MARGIN = 16
// The places of the fighters in the order, in the strip (a list of places, or the card in the middle of the turns)
const FIGHTER_PLACES = "li[data-token-id], section[data-token-id]"
// The list of those out of the fight during the turns (game_rooms/_out_of_fight, OutOfFightHelper::LIST_ID)
const OUT_OF_FIGHT_LIST_ID = "game-room-out-of-fight"
const MIN_SHEET_HEIGHT = 160

// Where each portrait stood before the server sent the strip again: the new strip slides them from there
let positionsBeforeSwap = null
// The place that had the keyboard focus before the strip was sent again (Alt and an arrow): it gets it back
let focusedKeyBeforeSwap = null
// The fresh rolls last played, and when: the tab of the game master hears its answer and the stream of its other
// tabs, the same strip twice; the second one does not play them again
let lastRollsPlayed = null
// The strip last drawn from the server: the tab that passed the turn gets the same strip twice, the answer to its
// click and its stream (TurnByTurns::StripSender, the same HTML); the second one is left out. Drawn again, it closed
// the menu of the round pill opened in between, and started the moves of the places over
let lastStripDrawn = null
// The content of the quick sheet open when the strip is sent again: shown in the new sheet while it loads afresh
let openSheetBeforeSwap = null

export default class extends Controller {
  static targets = [
    "portrait", "sheet", "conditionsDialog", "conditionsTitle"
  ]
  static values = {
    conditionsTitle: String, state: String, initiativeSides: Number, freshRolls: String, orderUrl: String, turn: String
  }

  // The buttons, the round and the faded players come drawn by the server for the state of the turn by turn: the
  // strip sent again shows at once as it is (data-reordering: the game master may change the order)
  connect() {
    this.reordering = this.element.hasAttribute("data-reordering")
    this.reopenRememberedSheet()
    this.showTheTurnSheet()
    if (this.freshRollsValue) this.showTheRolls()
    // Once every side has put away behind « +N » what does not fit (party_fit_controller.js, connected after this
    // one): measured before, the places all stood in the page, then most went away under the moves (« ça glitch
    // encore, vraiment beaucoup », Anthony, 5 December, thirteen fighters). Still before the page is drawn
    queueMicrotask(() => {
      const turnPassed = moveTheTurnStrip(this.element, this.portraitTargets)
      this.slideFromNotedPositions(turnPassed)
    })
    this.bringTheCurrentIntoView()
    this.giveFocusBack()
  }

  notePositions(event) {
    if (event.target.getAttribute("target") !== this.element.id) return

    const html = event.target.templateElement?.innerHTML
    if (html === lastStripDrawn) return (event.detail.render = () => {})
    lastStripDrawn = html

    // Those put away behind « +N » have no place to slide from
    positionsBeforeSwap = new Map(this.portraitTargets.filter((portrait) => portrait.getClientRects().length > 0)
      .map((portrait) => [portrait.dataset.groupKey, portrait.getBoundingClientRect().left]))
    noteTheTurnStrip(this.element, this.portraitTargets)
    const focused = this.element.contains(document.activeElement) ? document.activeElement : null
    focusedKeyBeforeSwap = focused?.closest("[data-combat-strip-target=portrait]")?.dataset.groupKey ?? null
    this.noteTheOpenSheet()
  }

  noteTheOpenSheet() {
    const sheet = this.sheetTargets.find((candidate) => !candidate.hidden)
    const frame = sheet?.querySelector("turbo-frame")
    openSheetBeforeSwap = frame ? { key: sheet.dataset.groupKey, content: [...frame.childNodes] } : null
  }

  // Only the sheet of the turn comes with the strip, the others load once shown (game_rooms/_combat_sheet): the one
  // reopened keeps what it showed until its new content comes, instead of opening empty
  fillWithItsLastContent(sheet) {
    const noted = openSheetBeforeSwap
    openSheetBeforeSwap = null
    const frame = sheet.querySelector("turbo-frame")
    if (noted?.key === sheet.dataset.groupKey && frame && !frame.hasChildNodes()) frame.replaceChildren(...noted.content)
  }

  giveFocusBack() {
    const key = focusedKeyBeforeSwap
    focusedKeyBeforeSwap = null
    if (key) this.portraitTargets.find((portrait) => portrait.dataset.groupKey === key)?.focus()
  }

  // Each portrait set back where it stood, then slid to its new place (the order of the rolls); one gone to the other
  // side of the card shows at its new place, instead of crossing the card. When the turn has passed,
  // turn_strip_moves.js moves them
  slideFromNotedPositions(turnPassed) {
    const positions = positionsBeforeSwap
    positionsBeforeSwap = null
    if (!positions || turnPassed || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    const card = this.element.querySelector("section[data-group-key]")?.getBoundingClientRect()
    const middle = card ? card.left + card.width / 2 : null
    this.portraitTargets.forEach((portrait) => {
      const before = positions.get(portrait.dataset.groupKey)
      if (before === undefined || portrait.getClientRects().length === 0) return

      const now = portrait.getBoundingClientRect().left
      if (middle !== null && (before < middle) !== (now < middle)) return showAtItsPlace(portrait.closest("li"))
      this.slidePlace(portrait.closest("li"), before - now, SLIDE_DURATION)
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
    this.stopFollowingThePointer()
  }

  // A drag still held when the strip is sent again (a roll moved the places): it ends here, and the order it started
  // from, now out of date, is never saved; the game master drags again on the new strip
  stopFollowingThePointer() {
    this.stopListeningToThePointer()
    this.lifted?.remove()
    this.lifted = null
    this.dragged = null
  }

  stopListeningToThePointer() {
    window.removeEventListener("pointermove", this.followPointer)
    window.removeEventListener("pointerup", this.releasePointer)
    window.removeEventListener("pointercancel", this.releasePointer)
    this.pressed = null
  }

  // Once, right after the rolls (of the creatures, of the players, or of reinforcements, by their keys): the strip is
  // sent again by the server with freshRolls, a reload never plays it. Once the turns run, the result of a
  // reinforcement shows a few seconds, then fades away (the game master no longer needs the rolls)
  showTheRolls() {
    const sides = { players: ["li[data-side=player]"], creatures: ["li:not([data-side=player])"] }
    const places = sides[this.freshRollsValue] ?? this.freshRollsValue.split(" ").map((key) => `li:has([data-group-key="${key}"])`)
    // The order of the strip, or the two sides of the card of the turn of the game master (game_rooms/_turn_strip)
    const marks = [...this.element.querySelectorAll(places.map((place) => `${place} [data-initiative-mark]`).join(", "))]
    const alreadyShownFor = this.timeSinceTheSameRollsPlayed()
    if (alreadyShownFor === null) {
      this.shuffleInitiatives(marks)
      lastRollsPlayed = { rolls: this.freshRollsValue, state: this.stateValue, at: performance.now() }
    }
    if (this.stateValue === "running") this.fadeAwayAfterShowing(marks, alreadyShownFor ?? 0)
  }

  // The same rolls just played by the strip this one replaces: how long ago, or null
  timeSinceTheSameRollsPlayed() {
    if (lastRollsPlayed?.rolls !== this.freshRollsValue || lastRollsPlayed.state !== this.stateValue) return null

    const elapsed = performance.now() - lastRollsPlayed.at
    return elapsed < SHUFFLE_DURATION + SHOWN_BEFORE_FADING ? elapsed : null
  }

  fadeAwayAfterShowing(marks, alreadyShownFor) {
    this.shuffleTimers ??= []
    const shownFor = (this.motionReduced() ? 0 : SHUFFLE_DURATION) + SHOWN_BEFORE_FADING - alreadyShownFor
    this.shuffleTimers.push(setTimeout(() => marks.forEach((mark) => this.fadeAway(mark)), Math.max(shownFor, 0)))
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
    const key = readStored(this.sheetStorageKey)
    const portrait = key && this.portraitTargets.find((candidate) => candidate.dataset.groupKey === key)
    const sheet = key && this.sheetTargets.find((candidate) => candidate.dataset.groupKey === key)
    if (!portrait || !sheet) return

    this.fillWithItsLastContent(sheet)
    sheet.hidden = false
    this.fitSheet(sheet)
    portrait.setAttribute("aria-expanded", "true")
  }

  get sheetStorageKey() {
    return `game_room_sheet:${window.location.pathname}`
  }

  // The quick sheet of the fighter whose turn it is: the panel of the turn of the game master (decision of 3 December),
  // open unless another sheet is, or unless he collapsed it on this very turn (remembered for the tab)
  showTheTurnSheet() {
    const sheet = this.turnSheet
    if (!sheet || this.sheetTargets.some((other) => !other.hidden)) return
    if (readStored(this.turnStorageKey) === this.turnValue) return

    sheet.hidden = false
    this.fitSheet(sheet)
    this.portraitOf(sheet)?.setAttribute("aria-expanded", "true")
  }

  // Above the card, as high as the screen leaves it (« ça déborde de l'écran », Anthony, 5 December): its bottom on the
  // card, its top SHEET_TOP_MARGIN under the top of the screen, what does not fit scrolling inside it
  fitSheet(sheet) {
    sheet.style.maxHeight = ""
    const roomAbove = sheet.getBoundingClientRect().bottom - SHEET_TOP_MARGIN
    sheet.style.maxHeight = `${Math.max(roomAbove, MIN_SHEET_HEIGHT)}px`
  }

  fitOpenSheet() {
    const sheet = this.sheetTargets.find((candidate) => !candidate.hidden)
    if (sheet) this.fitSheet(sheet)
  }

  collapseTurnSheet() {
    writeStored(this.turnStorageKey, this.turnValue)
    this.hideSheets()
  }

  // Its portrait collapses it when it shows, opens it again when it does not
  toggleTurnSheet(sheet) {
    if (!sheet.hidden) return this.collapseTurnSheet()

    writeStored(this.turnStorageKey, null)
    this.hideSheets()
    this.showTheTurnSheet()
  }

  get turnSheet() {
    return this.sheetTargets.find((sheet) => sheet.hasAttribute("data-turn-sheet"))
  }

  get turnStorageKey() {
    return `game_room_turn_sheet:${window.location.pathname}`
  }

  portraitOf(sheet) {
    return this.portraitTargets.find((portrait) => portrait.dataset.groupKey === sheet.dataset.groupKey)
  }

  // During a turn by turn, the game master drags a place of the strip with the mouse or a finger, or moves it with Alt
  // and an arrow. A drag made by hand rather than the native drag and drop: a portrait is a button, from which a
  // browser starts no native drag. One place dragged at a time: a second finger, or a press during a drag, is left alone
  pointerDown(event) {
    if (!this.reordering || event.button !== 0 || !event.isPrimary || this.dragged) return

    const place = event.target.closest("li[data-token-id]")
    if (!place) return

    this.stopListeningToThePointer()
    this.pressed = { place, list: place.parentElement, startX: event.clientX }
    this.followPointer = (moveEvent) => this.pointerMove(moveEvent)
    this.releasePointer = () => this.pointerUp()
    window.addEventListener("pointermove", this.followPointer)
    // A touch the browser takes back (to scroll the page) ends the press like a release
    window.addEventListener("pointerup", this.releasePointer, { once: true })
    window.addEventListener("pointercancel", this.releasePointer, { once: true })
  }

  // Past 6 px, the press becomes a drag: a copy of the place follows the pointer above the page, and the place
  // itself, emptied, moves among the others to where it would land, by their middles. During the turns, on either
  // side of the card (« je devrais pouvoir prendre une thumbnail de la barre de droite pour la drag and drop dans la
  // barre de gauche », Anthony, 5 December): the side under the pointer, else the nearest. The place moved inside its
  // list made the list scroll (it went past its end); its copy, laid on the page, moves nothing. The middles are read
  // in the layout (offsetLeft), never where a sliding place is drawn: it would flee from under the pointer
  pointerMove(event) {
    const { place, startX } = this.pressed
    if (!this.dragged) {
      if (Math.abs(event.clientX - startX) < 6) return

      this.liftPlace(place)
    }
    this.lifted.style.transform = `translateX(${event.clientX - startX}px)`
    const list = this.listUnder(event.clientX)
    const pointerX = this.pointerX(list, event.clientX)
    const others = [...list.querySelectorAll(":scope > li[data-token-id]")]
      .filter((other) => other !== place && other.getClientRects().length > 0)
    const next = others.find((other) => pointerX < this.middleOf(other)) ?? this.afterTheFighters(list, others, place)
    if (place.parentElement !== list || place.nextElementSibling !== next) {
      this.slideWhile(this.dropLists, () => list.insertBefore(place, next), DRAG_SLIDE_DURATION)
    }
  }

  // The place emptied where it stands, its copy above it; where it came from, to set it back if the order is refused
  liftPlace(place) {
    this.dragged = place
    this.cameFrom = { list: place.parentElement, next: place.nextElementSibling }
    this.dropLists = this.listsToDropIn(place)
    this.liftedFrom = place.getBoundingClientRect()
    this.lifted = laidCopy(place, this.liftedFrom, place.closest("dialog") ?? document.body)
    place.setAttribute("data-dragged", "")
  }

  // The row of the window of the fighters alone; else every side of the strip that takes a drop
  listsToDropIn(place) {
    if (place.parentElement.hasAttribute("data-whole-order")) return [place.parentElement]

    return [...this.element.querySelectorAll("ol[data-drop-list]")].filter((list) => !list.closest("[data-whole-order]"))
  }

  listUnder(clientX) {
    const distance = (list) => {
      const { left, right } = list.getBoundingClientRect()
      return Math.max(left - clientX, clientX - right, 0)
    }
    return this.dropLists.reduce((nearest, list) => (distance(list) < distance(nearest) ? list : nearest))
  }

  // In the list (relative: its places are measured from it), scroll included
  pointerX(list, clientX) {
    return clientX - list.getBoundingClientRect().left + list.scrollLeft
  }

  // Right after the last fighter of the list, before what follows them (« Hors combat », « +N »), where a dragged
  // fighter stops; in a list with no other fighter, next to the card
  afterTheFighters(list, others, place) {
    if (others.length === 0) return list.hasAttribute("data-ends-at-card") ? null : list.firstElementChild
    const following = others.at(-1).nextElementSibling
    return following === place ? place.nextElementSibling : following
  }

  middleOf(place) {
    return place.offsetLeft + place.offsetWidth / 2
  }

  // A change of the order, each place of the lists sliding from where it stood to its new place
  slideWhile(lists, change, duration) {
    const places = lists.flatMap((list) => [...list.children])
    const before = new Map(places.map((place) => [place, place.getBoundingClientRect().left]))
    change()
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    places.filter((place) => place !== this.dragged)
          .forEach((place) => this.slidePlace(place, before.get(place) - place.getBoundingClientRect().left, duration))
  }

  // The copy lands on the place, which shows again under it
  pointerUp() {
    this.stopListeningToThePointer()
    if (!this.dragged) return

    const place = this.dragged
    const lifted = this.lifted
    this.balanceAroundTheCard(this.dropLists)
    const to = place.getBoundingClientRect()
    const landing = `translate(${to.left - this.liftedFrom.left}px, ${to.top - this.liftedFrom.top}px)`
    this.dragged = null
    this.lifted = null
    lifted.animate([{ transform: lifted.style.transform }, { transform: landing }],
      { duration: DRAG_SLIDE_DURATION, easing: "cubic-bezier(0.2, 0.8, 0.2, 1)", fill: "forwards" })
      .finished.finally(() => {
        lifted.remove()
        place.removeAttribute("data-dragged")
      })
    // The release ends the drag: it must not open the quick sheet of the portrait
    this.draggedJustNow = true
    setTimeout(() => { this.draggedJustNow = false }, 0)
    this.saveNewOrder(place)
  }

  // Alt and an arrow: one place to the side; at the end of a side of the card, to the other side
  moveWithKeys(event) {
    if (!this.reordering || !event.altKey || !["ArrowLeft", "ArrowRight"].includes(event.key)) return

    event.preventDefault()
    const place = event.currentTarget.closest("li[data-token-id]")
    if (!place) return

    const lists = this.listsToDropIn(place)
    const move = this.keyMove(place, lists, event.key === "ArrowLeft")
    if (!move) return

    this.cameFrom = { list: place.parentElement, next: place.nextElementSibling }
    this.slideWhile(lists, move, DRAG_SLIDE_DURATION)
    this.balanceAroundTheCard(lists)
    event.currentTarget.focus()
    this.saveNewOrder(place, event.currentTarget)
  }

  // During the turns, the sides of the card keep the share the server gives them (TurnCardsHelper#room_turn_strip: half
  // of those in the fight on the left, the rest on the right): a place dropped on one side pushes the one at its far
  // end round to the other side, here at once (« la vignette la plus à gauche ne se décale dans la barre à droite
  // qu'après », Anthony, 5 December: it waited for the strip sent again). The order read in a circle is the same
  balanceAroundTheCard(lists) {
    const left = lists.find((list) => list.hasAttribute("data-ends-at-card"))
    const right = lists.find((list) => list !== left)
    if (!left || !right) return

    const crossed = []
    this.slideWhile(lists, () => {
      crossed.push(...movedRound(left, right))
      lists.forEach((list) => this.fitSide(list))
    }, DRAG_SLIDE_DURATION)
    crossed.forEach((place) => showAtItsPlace(place))
  }

  // The side worked out again for « +N » (party_fit_controller.js), once its places have changed
  fitSide(list) {
    const side = list.closest("[data-controller~=party-fit]")
    if (side) this.application.getControllerForElementAndIdentifier(side, "party-fit")?.fit()
  }

  // How a place moves one step, nil when it cannot: past its neighbour, or to the near end of the other side
  keyMove(place, lists, towardsLeft) {
    const neighbour = towardsLeft ? place.previousElementSibling : place.nextElementSibling
    if (neighbour?.matches("li[data-token-id]")) return () => (towardsLeft ? neighbour.before(place) : neighbour.after(place))

    const otherList = lists[lists.indexOf(place.parentElement) + (towardsLeft ? -1 : 1)]
    if (!otherList) return null

    const fighters = [...otherList.querySelectorAll(":scope > li[data-token-id]")]
    if (towardsLeft) return () => otherList.insertBefore(place, fighters.at(-1)?.nextElementSibling ?? null)
    return () => otherList.insertBefore(place, fighters[0] ?? otherList.firstElementChild)
  }

  // The new order saved at once; refused by the server, the place slides back to where it came from
  async saveNewOrder(place, focused = null) {
    const { list, next } = this.cameFrom
    if (place.parentElement === list && place.nextElementSibling === next) return

    const lists = this.listsToDropIn(place)
    if (!(await this.saveOrder(place.parentElement))) {
      this.slideWhile(lists, () => list.insertBefore(place, next), SLIDE_DURATION)
    }
    focused?.focus()
  }

  // The order of the fighters saved by the server, read from left to right; true once saved
  async saveOrder(list) {
    const body = new FormData()
    this.placesInOrder(list).forEach((place) => body.append("token_ids[]", place.dataset.tokenId))
    const response = await fetch(this.orderUrlValue, { method: "PATCH", body, headers: requestHeaders() }).catch(() => null)
    return response?.ok === true
  }

  // The row of the window of the fighters holds the whole order (data-whole-order, game_rooms/_fighters_window); else
  // the places of the strip: its list, or during the turns those on the left of the card, the card, then those on
  // its right, never the copies of the window. During the turns the strip is a circle around the card
  // (TurnCardsHelper): read again from the first of the order (data-first-group-key), those out of the fight after
  placesInOrder(list) {
    if (list.hasAttribute("data-whole-order")) return [...list.querySelectorAll(":scope > li[data-token-id]")]

    const places = [...this.element.querySelectorAll(FIGHTER_PLACES)]
      .filter((place) => !place.closest("[data-whole-order]"))
    const firstKey = this.element.dataset.firstGroupKey
    if (!firstKey) return places

    const inFight = places.filter((place) => !place.closest(`#${OUT_OF_FIGHT_LIST_ID}`))
    const first = Math.max(inFight.findIndex((place) => groupKeyOf(place) === firstKey), 0)
    const outOfFight = places.filter((place) => !inFight.includes(place))
    return [...inFight.slice(first), ...inFight.slice(0, first), ...outOfFight]
  }

  // A picture of the window of the fighters: the window closes, the quick sheet of the fighter opens above the strip
  // (decision of Anthony, 5 December); a drag released on it opens nothing
  openSheetFromWindow(event) {
    if (this.draggedJustNow) return

    event.currentTarget.closest("dialog")?.close()
    this.toggleSheet(event)
  }

  toggleSheet(event) {
    if (this.draggedJustNow) return
    if (event.currentTarget.dataset.windowUrl) return this.openWindow(event.currentTarget)

    const key = event.currentTarget.dataset.groupKey
    const sheet = this.sheetTargets.find((candidate) => candidate.dataset.groupKey === key)
    if (sheet === this.turnSheet) return this.toggleTurnSheet(sheet)

    const opening = sheet.hidden
    this.hideSheets()
    if (!opening) return this.closeSheets()

    sheet.hidden = false
    this.fitSheet(sheet)
    event.currentTarget.setAttribute("aria-expanded", "true")
    writeStored(this.sheetStorageKey, key)
  }

  // A creature has no quick sheet: its window, in two tabs « En jeu » and « Fiche » (game_tables/npcs/_window_tabs),
  // loads into its frame and opens once arrived (frame_dialog_controller.js); a quick sheet left open goes
  openWindow(opener) {
    this.closeSheets()
    Turbo.visit(opener.dataset.windowUrl, { frame: opener.dataset.windowFrame })
  }

  // Escape, a click elsewhere, a creature taken: the sheet opened goes, the one of the turn stays or comes back. The
  // Escape that closes a sheet goes no further: the room would ask to leave the game (game_room_panels_controller.js)
  closeSheets(event) {
    if (this.hasConditionsDialogTarget && this.conditionsDialogTarget.open) return
    const sheetOpen = this.sheetTargets.some((sheet) => !sheet.hidden && sheet !== this.turnSheet)
    if (sheetOpen && event?.type === "keydown") event.preventDefault()

    this.hideSheets()
    this.showTheTurnSheet()
  }

  hideSheets() {
    this.sheetTargets.forEach((sheet) => { sheet.hidden = true })
    writeStored(this.sheetStorageKey, null)
    // The portraits, and on the card of the turn of the game master its picture and « Fiche rapide »
    this.element.querySelectorAll("[aria-controls^='combat-sheet-'][aria-expanded]").forEach((opener) => {
      opener.setAttribute("aria-expanded", "false")
    })
  }

  closeOnOutsideClick(event) {
    if (this.hasConditionsDialogTarget && this.conditionsDialogTarget.open) return
    // A condition just removed by this click is no longer in the page: not a click elsewhere
    if (!event.target.isConnected) return
    if (!this.element.contains(event.target)) this.closeSheets()
  }

  // On a narrow screen the portraits scroll: the one whose turn it is (data-current, from the server) is brought into
  // view, in the middle
  bringTheCurrentIntoView() {
    const current = this.portraitTargets.find((portrait) => portrait.hasAttribute("data-current"))
    if (current) this.showCurrent(current)
  }

  showCurrent(portrait) {
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    const list = portrait.closest("ol")
    const offset = portrait.getBoundingClientRect().left - list.getBoundingClientRect().left
    const left = list.scrollLeft + offset - (list.clientWidth - portrait.offsetWidth) / 2
    list.scrollTo({ left, behavior: reducedMotion ? "auto" : "smooth" })
  }

  // « Ajouter un état » on the card of a fighter: the window of the conditions, for that fighter; it takes the focus
  openConditions({ detail: { name, url, opener } }) {
    this.conditionsUrl = url
    this.conditionsOpener = opener
    this.conditionsTitleTarget.textContent = this.conditionsTitleValue.replace("__NAME__", name)
    this.conditionsDialogTarget.showModal()
    this.conditionsDialogTarget.focus()
  }

  // Saved by the server, which answers with the list of the conditions of that fighter, in the order they were added
  async pickCondition(event) {
    this.closeConditions()
    const body = new FormData()
    body.append("key", event.params.key)
    const headers = { ...requestHeaders(), Accept: "text/vnd.turbo-stream.html" }
    const response = await fetch(this.conditionsUrl, { method: "POST", body, headers }).catch(() => null)
    if (response?.ok) Turbo.renderStreamMessage(await response.text())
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

// Storage can be blocked (private window): the sheet still opens, only the room forgets it (an open sheet, a sheet of
// the turn collapsed)
const readStored = (storageKey) => {
  try {
    return sessionStorage.getItem(storageKey)
  } catch {
    return null
  }
}

const writeStored = (storageKey, value) => {
  try {
    if (value) sessionStorage.setItem(storageKey, value)
    else sessionStorage.removeItem(storageKey)
  } catch {
    // Nothing to do: the room opens with no quick sheet next time
  }
}

// The places gone round from one side of the card to the other: the far left one to the end of the right side, or
// the far right one to the start of the left side, until the left side holds half of those in the fight
const movedRound = (left, right) => {
  const fightersOf = (list) => [...list.querySelectorAll(":scope > li[data-token-id]")]
  const leftShare = Math.floor((fightersOf(left).length + fightersOf(right).length + 1) / 2)
  const moved = []
  while (fightersOf(left).length > leftShare) {
    const place = fightersOf(left)[0]
    const lastOnTheRight = fightersOf(right).at(-1)
    lastOnTheRight ? lastOnTheRight.after(place) : right.prepend(place)
    moved.push(place)
  }
  while (fightersOf(left).length < leftShare) {
    const place = fightersOf(right).at(-1)
    const firstOnTheLeft = fightersOf(left)[0]
    firstOnTheLeft ? firstOnTheLeft.before(place) : left.append(place)
    moved.push(place)
  }
  return moved
}

const showAtItsPlace = (place) => {
  place.animate(showingAtItsPlace(place),
    { duration: SLIDE_DURATION, easing: "cubic-bezier(0.2, 0.8, 0.2, 1)" })
}

const requestHeaders = () => {
  return { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content, ...tableLanguageHeaders() }
}

// The fighter of a place: the card carries its key, a place of the strip its portrait
const groupKeyOf = (place) => {
  return place.dataset.groupKey ?? place.querySelector("[data-group-key]")?.dataset.groupKey
}
