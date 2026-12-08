import { Controller } from "@hotwired/stimulus"

// « Agir » of the game master's bottom. A creature plays: its card, as a window above it. A player plays: the creatures
// of the fight light up on the board until he picks the one that reacts, by its token or its portrait, whose window
// opens (mockup turn-bottom.html, « reacting »); the player's own token or portrait opens their card (decision of
// Anthony, 8 December). The strip is sent again at each turn, so both are kept here and put back on connect
let openedByTheGameMaster = false
let reactingChosen = false

export default class extends Controller {
  static targets = ["window", "opener", "hint"]
  static values = { playerPlays: Boolean, playingKey: String, playingToken: Number }

  connect() {
    this.show(openedByTheGameMaster)
    if (reactingChosen) this.react(this.playerPlaysValue)
  }

  toggle() {
    if (!this.windowTarget.hidden || reactingChosen) return this.closeAll()

    this.playerPlaysValue ? this.react(true) : this.show(true)
  }

  // Échap closes the window of an attack or of a roll first, the card stays under it; the Escape used here never asks
  // to leave the room (game_room_panels_controller.js#askToLeave)
  close(event) {
    if ((this.windowTarget.hidden && !reactingChosen) || document.querySelector("dialog[open]")) return

    event.preventDefault()
    this.closeAll()
    this.openerTarget.focus()
  }

  closeAll() {
    this.show(false)
    if (reactingChosen) this.react(false)
  }

  // A creature lit on the board, clicked: its window opens as from its portrait (combat_strip_controller.js#openWindow)
  pickOnBoard({ detail: { tokenId } }) {
    if (!reactingChosen) return
    if (tokenId === this.playingTokenValue) return this.openTheCard()

    this.portraitOfToken(tokenId)?.click()
    this.react(false)
  }

  // Listened in the capture phase, before the portrait opens its window: the player who plays gets their card instead
  pickPortrait(event) {
    const portrait = event.target.closest?.(PORTRAIT)
    if (!reactingChosen || !portrait) return
    if (portrait.dataset.groupKey !== this.playingKeyValue) return this.react(false)

    event.stopPropagation()
    this.openTheCard()
  }

  openTheCard() {
    this.react(false)
    this.show(true)
  }

  show(opened) {
    openedByTheGameMaster = opened
    this.windowTarget.hidden = !opened
    this.openerTarget.setAttribute("aria-expanded", String(opened))
  }

  react(reacting) {
    const wasReacting = reactingChosen
    reactingChosen = reacting
    this.hintTarget.hidden = !reacting
    this.openerTarget.setAttribute("aria-pressed", String(reacting))
    if (reacting || wasReacting) this.lightTheCreatures(reacting ? this.tokensToPick() : [])
  }

  // The rings of the board's aim (room_board_controller.js#aim), breathing; an empty list takes them away
  lightTheCreatures(reachable) {
    window.dispatchEvent(new CustomEvent("turn-attack:aim", {
      detail: { attacker: null, reachable, chosen: null, calling: true }
    }))
  }

  // A creature's place in the strip is keyed by its token (CombatStrip.place_key)
  tokensToPick() {
    const creatures = [...document.querySelectorAll(`${PORTRAIT}[data-group-key^="token-"]`)]
      .map((portrait) => Number(portrait.dataset.groupKey.replace("token-", "")))
    return this.hasPlayingTokenValue ? [...creatures, this.playingTokenValue] : creatures
  }

  portraitOfToken(tokenId) {
    return document.querySelector(`${PORTRAIT}[data-group-key="token-${tokenId}"]`)
  }
}

const PORTRAIT = "button[data-combat-strip-target=portrait]"
