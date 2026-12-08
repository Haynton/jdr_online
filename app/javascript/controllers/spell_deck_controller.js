import { Controller } from "@hotwired/stimulus"

const SCREEN_MARGIN = 16
const BIG_CARD_HEIGHT = 600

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
// before they arrive opened once they do. The hand steps aside while a big card or « Grimoire » is open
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

  bigCardTargetConnected(bigCard) {
    if (this.awaitedKey !== bigCard.dataset.key) return

    this.awaitedKey = null
    this.open(bigCard.dataset.key)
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
  }

  closeGrimoire() {
    if (!this.grimoireIsOpen) return

    this.grimoireTarget.hidden = true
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
    this.open(card.dataset.key)
  }

  open(key) {
    const bigCard = this.bigCardTargets.find((candidate) => candidate.dataset.key === key)
    if (!bigCard) {
      this.awaitedKey = key
      return this.load()
    }
    this.cardTargets.forEach((card) => card.setAttribute("aria-pressed", String(card.dataset.key === key)))
    this.bigCardTargets.forEach((each) => { each.hidden = each !== bigCard })
    this.offerSlots(Number(bigCard.dataset.level ?? 0))
    if (this.hasFanTarget) this.fanTarget.hidden = true
    if (this.grimoireIsOpen) this.grimoireTarget.hidden = true
    this.showHand(false)
    this.place()
    this.openBigCard?.focus({ focusVisible: false })
  }

  closeCard() {
    const chosen = this.cardTargets.find((card) => card.getAttribute("aria-pressed") === "true")
    this.bigCardTargets.forEach((bigCard) => { bigCard.hidden = true })
    this.cardTargets.forEach((card) => card.setAttribute("aria-pressed", "false"))
    if (this.hasFanTarget) this.fanTarget.hidden = false
    this.showHand(true)
    this.resetSlots()
    chosen?.focus({ focusVisible: false })
  }

  close(event) {
    if (!this.isOpen || document.querySelector("dialog[open]")) return

    event?.preventDefault()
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
    this.awaitedKey = null
    this.grimoireAwaited = false
    this.deckTarget.hidden = true
    this.showOpened()
  }

  // The big card in the middle of the screen, as tall as it allows
  place() {
    const bigCard = this.openBigCard
    if (!bigCard) return

    const height = Math.min(window.innerHeight - 2 * SCREEN_MARGIN, BIG_CARD_HEIGHT)
    bigCard.style.height = `${height}px`
    bigCard.style.top = `${(window.innerHeight - height) / 2}px`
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

  showOpened() {
    this.openerTargets.forEach((opener) => opener.setAttribute("aria-expanded", String(this.isOpen)))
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
