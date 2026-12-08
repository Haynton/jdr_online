import { Controller } from "@hotwired/stimulus"

// The big card of a spell read before choosing it (mockup turn-bottom.html, « big-card »), copied from its template
// (game_rooms/spell_hand/_peek_faces): above the card of the hand under the pointer, after a short pause so that a
// sweep does not flash it, at once for the keyboard; beside the list of « Grimoire », following the pointer and the
// keyboard. The templates come with the frame of the deck: the hand asks it to load at the first card hovered
const SHOW_DELAY = 220
const EDGE = 8

export default class extends Controller {
  static targets = ["face", "handPeek", "grimoirePeek"]

  disconnect() {
    clearTimeout(this.timer)
  }

  hover(event) {
    const card = this.cardOf(event)
    if (!card || card.contains(event.relatedTarget)) return

    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.showAbove(card), SHOW_DELAY)
  }

  focus(event) {
    const card = this.cardOf(event)
    if (card) this.showAbove(card)
  }

  leave(event) {
    const card = this.cardOf(event)
    if (card && card.contains(event.relatedTarget)) return

    this.hide()
  }

  hide() {
    clearTimeout(this.timer)
    this.waitingCard = null
    if (this.hasHandPeekTarget) delete this.handPeekTarget.dataset.shown
  }

  showInGrimoire(event) {
    const row = event.target.closest("button[data-key]")
    if (!row || !this.hasGrimoirePeekTarget || !this.fill(this.grimoirePeekTarget, row.dataset.key)) return

    this.markShown()
  }

  // The row of the card shown, lit; again once the list is morphed (a spell put in hand)
  markShown() {
    if (!this.hasGrimoirePeekTarget) return

    const key = this.grimoirePeekTarget.dataset.key
    this.grimoirePeekTarget.parentElement.querySelectorAll("button[data-key]").forEach((row) => {
      row.toggleAttribute("data-shown", row.dataset.key === key)
    })
  }

  grimoirePeekTargetConnected() {
    this.markShown()
  }

  showAbove(card) {
    if (!this.hasHandPeekTarget) return
    if (!this.fill(this.handPeekTarget, card.dataset.key)) return this.askForTheDeck(card)

    const peek = this.handPeekTarget
    peek.dataset.shown = ""
    const cardBox = card.getBoundingClientRect()
    const middle = cardBox.left + cardBox.width / 2
    const left = Math.min(Math.max(middle - peek.offsetWidth / 2, EDGE), window.innerWidth - peek.offsetWidth - EDGE)
    peek.style.left = `${left}px`
    peek.style.top = `${Math.max(EDGE, cardBox.bottom - peek.offsetHeight)}px`
  }

  fill(peek, key) {
    if (peek.dataset.key === key) return true

    const face = this.faceTargets.find((template) => template.dataset.key === key)
    if (!face) return false

    peek.replaceChildren(face.content.cloneNode(true))
    peek.dataset.key = key
    return true
  }

  cardOf(event) {
    return event.target.closest?.("[data-key]")
  }

  askForTheDeck(card) {
    this.waitingCard = card
    this.application.getControllerForElementAndIdentifier(this.element, "spell-deck")?.load()
  }

  // The deck arrived while the pointer still rests on the card that asked for it
  showTheWaitingCard() {
    const card = this.waitingCard
    this.waitingCard = null
    if (card?.matches(":hover")) this.showAbove(card)
  }
}
