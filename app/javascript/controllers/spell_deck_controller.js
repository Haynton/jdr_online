import { Controller } from "@hotwired/stimulus"

const SCREEN_MARGIN = 16
const BIG_CARD_HEIGHT = 600
// The big card of the hand: shown after a short pause so that a sweep does not flash it, kept a moment after the
// pointer leaves so that it may reach the card above, 8 px over the card of the hand, 16 px beside « Grimoire »
const SHOW_DELAY = 220
const HIDE_DELAY = 160
const ABOVE_THE_CARD = 8
const BESIDE_GRIMOIRE = 16
const EDGE = 8
const WIDE_SCREEN = "(min-width: 768px)"

// The deck of spells of a player (game_rooms/_spell_deck, decisions of Anthony, 4 December), around their card, out of
// a fight as on their turn: « Sorts » opens it above the card, one pile a level; a tab of the band of the levels shows
// the pile of its level (filter). A card chosen opens big in the middle of the screen (place: 600 px tall at most), over
// the band, the piles put away meanwhile. The tabs then offer the levels that may pay the spell, the lowest chosen (or
// the one chosen before, still fit), which the big card shows as labels of those tabs (markChosen); a cantrip, the tab
// of the cantrips, which spends none. Escape closes the big card, then the deck
// (taken from the room: it would ask to leave the game, game_room_panels_controller.js#askToLeave); a click beside
// closes both. Drawn again by the server after « Lancer » or « Utiliser »: a deck that comes back open (a refusal)
// opens its big card again.
// Above the turn card of a player, the deck is their hand (game_rooms/_spell_hand_region): the spells at hand drawn
// with the card, then « Grimoire »; the big cards and « Grimoire » loaded once « Sorts » opens it (frame), a card chosen
// before they arrive opened once they do. Its big card (decisions of Anthony, 8 December: one card, cast from it in one
// click) opens above the card of the hand under the pointer and stays while the pointer is on either, a click keeps it
// open (pinned); beside « Grimoire », the one of the line pointed at. On a phone, in the middle of the screen, the hand
// and « Grimoire » put away meanwhile
export default class extends Controller {
  static targets = ["opener", "deck", "fan", "pile", "noSpell", "card", "bigCard", "slot", "slotChoice", "hand",
    "frame", "grimoire", "grimoireOpener"]

  deckTargetConnected() {
    this.showOpened()
    const refused = this.bigCardTargets.find((bigCard) => !bigCard.hidden)
    if (refused) this.open(refused.dataset.key)
  }

  openerTargetConnected() {
    this.showOpened()
  }

  toggle() {
    if (!this.hasDeckTarget) return

    if (this.isOpen) return this.closeDeck()

    this.deckTarget.hidden = false
    this.load()
    this.showOpened()
  }

  // Written once: Turbo loads a frame again each time its attribute is written, even to the same value, and a second
  // answer put back a closed « Grimoire » over the one just opened
  load() {
    this.frameTargets.filter((frame) => frame.loading !== "eager").forEach((frame) => { frame.loading = "eager" })
  }

  disconnect() {
    clearTimeout(this.showTimer)
    clearTimeout(this.hideTimer)
  }

  bigCardTargetConnected(bigCard) {
    const awaited = this.awaited
    if (awaited?.key !== bigCard.dataset.key) return

    this.awaited = null
    if (awaited.pinned || awaited.anchor?.matches(":hover") || this.awaitedByTheGrimoire(awaited)) {
      this.open(awaited.key, awaited)
    }
  }

  // The card of its first line, asked by « Grimoire » before the big cards came: shown if it is still open
  awaitedByTheGrimoire(awaited) {
    return !awaited.anchor && this.grimoireIsOpen
  }

  grimoireTargetConnected() {
    if (!this.grimoireAwaited) return

    this.grimoireAwaited = false
    this.openGrimoire()
  }

  openGrimoire() {
    if (!this.hasGrimoireTarget) {
      this.grimoireAwaited = true
      return this.load()
    }
    this.grimoireTarget.hidden = false
    this.showHand(false)
    this.grimoireTarget.focus({ focusVisible: false })
    const firstLine = this.grimoireTarget.querySelector("button[data-key]")
    if (firstLine && this.wideScreen) this.open(firstLine.dataset.key, { pinned: false })
  }

  closeGrimoire() {
    if (!this.grimoireIsOpen) return

    this.grimoireTarget.hidden = true
    if (this.openBigCard) this.closeCard({ giveFocusBack: false })
    this.showHand(true)
    if (this.hasGrimoireOpenerTarget) this.grimoireOpenerTarget.focus({ focusVisible: false })
  }

  // The morphing of the card writes the deck closed and the hand shown, as the server draws them: what is open stays
  keepShown(event) {
    if (event.detail.attributeName !== "hidden") return
    if (event.target === this.deckTarget || this.handTargets.includes(event.target)) event.preventDefault()
  }

  showHand(shown) {
    this.handTargets.forEach((hand) => { hand.hidden = !shown })
  }

  // A tab chosen while no card is open: the pile of its level
  filter() {
    this.markChosen()
    if (this.openBigCard) return

    this.showLevel(this.chosenLevel)
  }

  choose({ currentTarget: card }) {
    clearTimeout(this.showTimer)
    this.open(card.dataset.key, { anchor: card })
  }

  // A card of the hand under the mouse: its big card above it, after a pause, unless one is kept open
  hover(event) {
    const card = event.target.closest("button[data-key]")
    if (event.pointerType !== "mouse" || !card || card.contains(event.relatedTarget)) return

    clearTimeout(this.hideTimer)
    if (this.pinned) return

    clearTimeout(this.showTimer)
    this.showTimer = setTimeout(() => this.open(card.dataset.key, { anchor: card, pinned: false }), SHOW_DELAY)
  }

  // Off a card of the hand or off its big card: put away unless the pointer reached the other, or it is kept open
  leave(event) {
    if (event.pointerType !== "mouse" || this.pinned || this.grimoireIsOpen) return

    clearTimeout(this.showTimer)
    clearTimeout(this.hideTimer)
    this.hideTimer = setTimeout(() => {
      const card = this.openBigCard
      if (card && !this.pinned && !card.matches(":hover")) this.closeCard({ giveFocusBack: false })
    }, HIDE_DELAY)
  }

  // The line of « Grimoire » pointed at or reached with the keyboard: its big card beside it
  showInGrimoire(event) {
    const line = event.target.closest("button[data-key]")
    if (!line || !this.wideScreen || line.dataset.key === this.openBigCard?.dataset.key) return

    this.open(line.dataset.key, { pinned: false })
  }

  open(key, { anchor = null, pinned = true } = {}) {
    const bigCard = this.bigCardTargets.find((candidate) => candidate.dataset.key === key)
    if (!bigCard) {
      this.awaited = { key, anchor, pinned }
      return this.load()
    }
    // A card left just before (leave) must not hide the one opened now
    clearTimeout(this.hideTimer)
    this.pinned = pinned
    this.anchor = anchor ?? this.handCardOf(key)
    this.cardTargets.forEach((card) => card.setAttribute("aria-pressed", String(card.dataset.key === key)))
    this.bigCardTargets.forEach((each) => { each.hidden = each !== bigCard })
    this.offerSlots(Number(bigCard.dataset.level ?? 0))
    this.putAwayAroundTheCard()
    this.markShown()
    this.place()
    if (pinned) bigCard.focus({ focusVisible: false })
  }

  // Out of the hand, and on a phone, the big card is alone in the middle of the screen
  putAwayAroundTheCard() {
    if (this.hasFanTarget) this.fanTarget.hidden = true
    if (this.hasHandTarget && this.wideScreen) return

    if (this.grimoireIsOpen) this.grimoireTarget.hidden = true
    this.showHand(false)
  }

  closeCard({ giveFocusBack = true } = {}) {
    const chosen = this.cardTargets.find((card) => card.getAttribute("aria-pressed") === "true")
    this.pinned = false
    this.bigCardTargets.forEach((bigCard) => { bigCard.hidden = true })
    this.cardTargets.forEach((card) => card.setAttribute("aria-pressed", "false"))
    if (this.hasFanTarget) this.fanTarget.hidden = false
    this.showHand(!this.grimoireIsOpen)
    this.resetSlots()
    this.markShown()
    if (giveFocusBack) chosen?.focus({ focusVisible: false })
  }

  // The line of « Grimoire » whose big card is open, lit; again once the list is morphed (a spell put in hand)
  markShown() {
    if (!this.hasGrimoireTarget) return

    const key = this.openBigCard?.dataset.key
    this.grimoireTarget.querySelectorAll("button[data-key]").forEach((line) => {
      line.toggleAttribute("data-shown", line.dataset.key === key)
    })
  }

  handCardOf(key) {
    return this.handTargets.flatMap((hand) => [...hand.querySelectorAll("button[data-key]")])
      .find((card) => card.dataset.key === key)
  }

  close(event) {
    if (!this.isOpen || document.querySelector("dialog[open]")) return

    event?.preventDefault()
    if (this.grimoireIsOpen) return this.closeGrimoire()
    if (this.openBigCard) return this.closeCard()
    if (this.grimoireIsOpen) return this.closeGrimoire()

    this.closeDeck()
    if (event?.type === "keydown" && this.hasOpenerTarget) this.openerTarget.focus()
  }

  closeOutside({ target }) {
    if (!this.isOpen || !target.isConnected || this.element.contains(target)) return
    if (target.closest("dialog")) return

    this.closeDeck()
  }

  closeDeck() {
    if (this.openBigCard) this.closeCard()
    this.closeGrimoire()
    this.awaited = null
    this.grimoireAwaited = false
    this.deckTarget.hidden = true
    this.showOpened()
  }

  // The big card in the middle of the screen, as tall as it allows; the one of the hand beside « Grimoire » or above
  // its card (on a phone, its classes put it in the middle)
  place() {
    const bigCard = this.openBigCard
    if (!bigCard) return
    if (this.hasHandTarget) return this.placeTheHandCard(bigCard)

    const height = Math.min(window.innerHeight - 2 * SCREEN_MARGIN, BIG_CARD_HEIGHT)
    bigCard.style.height = `${height}px`
    bigCard.style.top = `${(window.innerHeight - height) / 2}px`
  }

  placeTheHandCard(bigCard) {
    bigCard.style.removeProperty("left")
    bigCard.style.removeProperty("top")
    if (!this.wideScreen) return

    // Its size before the animation that grows it, which getBoundingClientRect would read
    const [width, height] = [bigCard.offsetWidth, bigCard.offsetHeight]
    const [left, top] = this.handCardCorner(width, height)
    bigCard.style.left = `${Math.min(Math.max(left, EDGE), window.innerWidth - width - EDGE)}px`
    bigCard.style.top = `${Math.min(Math.max(top, EDGE), window.innerHeight - height - EDGE)}px`
  }

  handCardCorner(width, height) {
    if (this.grimoireIsOpen) {
      // On its right, or on its left once « Grimoire » is moved too near the right of the screen
      const grimoire = this.grimoireTarget.getBoundingClientRect()
      const roomOnTheRight = grimoire.right + BESIDE_GRIMOIRE + width + EDGE <= window.innerWidth
      return [roomOnTheRight ? grimoire.right + BESIDE_GRIMOIRE : grimoire.left - BESIDE_GRIMOIRE - width, grimoire.top]
    }
    if (this.anchor?.isConnected) {
      const card = this.anchor.getBoundingClientRect()
      return [card.left + card.width / 2 - width / 2, card.top - ABOVE_THE_CARD - height]
    }
    return [(window.innerWidth - width) / 2, (window.innerHeight - height) / 2]
  }

  get wideScreen() {
    return window.matchMedia(WIDE_SCREEN).matches
  }

  // The tabs that pay a spell of this level: its level or higher, one left at least; for a cantrip, its own tab
  offerSlots(level) {
    const fit = this.slotTargets.filter((slot) => this.pays(slot, level))
    const kept = fit.find((slot) => slot.checked) ?? fit[0]
    this.slotTargets.forEach((slot) => {
      slot.disabled = !fit.includes(slot)
      slot.checked = slot === kept
    })
    this.markChosen()
  }

  markChosen() {
    const chosen = this.slotTargets.find((slot) => slot.checked)
    this.slotChoiceTargets.forEach((choice) => {
      choice.toggleAttribute("data-chosen", choice.htmlFor === chosen?.id)
    })
  }

  pays(slot, level) {
    if (level === 0) return this.levelOf(slot) === 0

    return this.levelOf(slot) >= level && this.leftIn(slot) > 0
  }

  // Back to the piles: every tab may be chosen again, the one chosen kept (else the first)
  resetSlots() {
    this.slotTargets.forEach((slot) => { slot.disabled = false })
    if (!this.slotTargets.some((slot) => slot.checked) && this.slotTargets[0]) this.slotTargets[0].checked = true
    this.showLevel(this.chosenLevel)
  }

  showLevel(level) {
    this.pileTargets.forEach((pile) => { pile.hidden = Number(pile.dataset.level) !== level })
    if (this.hasNoSpellTarget) this.noSpellTarget.hidden = this.pileTargets.some((pile) => !pile.hidden)
  }

  get chosenLevel() {
    const chosen = this.slotTargets.find((slot) => slot.checked)
    return chosen ? this.levelOf(chosen) : 0
  }

  levelOf(slot) {
    return Number(slot.dataset.level)
  }

  leftIn(slot) {
    return Number(slot.dataset.left)
  }

  // The board rises from under the hand open, and comes back down once it closes (board_zoom_controller.js)
  showOpened() {
    this.openerTargets.forEach((opener) => opener.setAttribute("aria-expanded", String(this.isOpen)))
    window.dispatchEvent(new CustomEvent("board:covered", { detail: { cover: this.isOpen ? this.deckTarget : null } }))
  }

  get openBigCard() {
    return this.bigCardTargets.find((bigCard) => !bigCard.hidden)
  }

  get grimoireIsOpen() {
    return this.hasGrimoireTarget && !this.grimoireTarget.hidden
  }

  get isOpen() {
    return this.hasDeckTarget && !this.deckTarget.hidden
  }
}
