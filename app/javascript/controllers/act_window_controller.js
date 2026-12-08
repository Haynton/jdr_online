import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// « Agir » of the game master's card (mockup turn-bottom.html, actionWindow). A creature plays: the window of its
// actions, above the card. A player plays: the creatures of the fight light up on the board until one is picked, by its
// token or its portrait, whose window of actions opens; the portrait of the player who plays opens theirs. The strip is
// sent again at each turn: the choice is kept here, and a window opened for the one who plays follows the turn
let reactingChosen = false
let followsTheTurn = false

export default class extends Controller {
  static targets = ["opener", "hint"]
  static values = { url: String, playingToken: Number, playerPlays: Boolean, playingKey: String }

  connect() {
    this.dialog = document.getElementById(DIALOG_ID)
    this.noteClosed = () => this.openerTarget.setAttribute("aria-expanded", "false")
    this.dialog?.addEventListener("close", this.noteClosed)
    this.openerTarget.setAttribute("aria-expanded", String(Boolean(this.dialog?.open)))
    if (reactingChosen) this.react(this.playerPlaysValue)
    this.followTheTurn()
  }

  disconnect() {
    this.dialog?.removeEventListener("close", this.noteClosed)
  }

  toggle() {
    if (this.dialog?.open || reactingChosen) return this.closeAll()

    this.playerPlaysValue ? this.react(true) : this.openFor(this.playingTokenValue, { followingTheTurn: true })
  }

  // Échap leaves the choice of the creature that reacts; the window of the actions closes by itself (frame-dialog).
  // The Escape used here never asks to leave the room (game_room_panels_controller.js#askToLeave)
  close(event) {
    if (!reactingChosen || document.querySelector("dialog[open]")) return

    event.preventDefault()
    this.react(false)
    this.openerTarget.focus()
  }

  closeAll() {
    this.dialog?.close()
    if (reactingChosen) this.react(false)
  }

  // A creature lit on the board, clicked
  pickOnBoard({ detail: { tokenId } }) {
    if (!reactingChosen) return

    this.openFor(tokenId)
  }

  // Listened in the capture phase, before the portrait opens the sheet: a creature of the fight or the player who plays
  // opens their window of actions instead; any other portrait ends the choice and opens its sheet
  pickPortrait(event) {
    const portrait = event.target.closest?.(PORTRAIT)
    if (!reactingChosen || !portrait) return

    const tokenId = this.tokenOfPortrait(portrait)
    if (!tokenId) return this.react(false)

    event.stopPropagation()
    this.openFor(tokenId)
  }

  openFor(tokenId, { followingTheTurn = false } = {}) {
    if (!tokenId) return

    followsTheTurn = followingTheTurn
    this.react(false)
    this.openerTarget.setAttribute("aria-expanded", "true")
    Turbo.visit(this.urlValue.replace(TOKEN_PLACEHOLDER, tokenId), { frame: FRAME })
  }

  // The turn passed while « Agir » showed the one who played: the window shows the one who plays now, a creature;
  // a player plays now, it closes
  followTheTurn() {
    const shownToken = Number(document.getElementById(FRAME)?.dataset.tokenId)
    if (!followsTheTurn || !this.dialog?.open || shownToken === this.playingTokenValue) return
    if (this.playerPlaysValue) return this.dialog.close()

    this.openFor(this.playingTokenValue, { followingTheTurn: true })
  }

  react(reacting) {
    const wasReacting = reactingChosen
    reactingChosen = reacting
    this.hintTarget.hidden = !reacting
    this.openerTarget.setAttribute("aria-pressed", String(reacting))
    if (reacting || wasReacting) this.lightTheCreatures(reacting ? this.creatureTokens() : [])
  }

  // The rings of the board's aim (room_board_controller.js#aim), breathing; an empty list takes them away
  lightTheCreatures(reachable) {
    window.dispatchEvent(new CustomEvent("turn-attack:aim", {
      detail: { attacker: null, reachable, chosen: null, calling: true }
    }))
  }

  // A creature's place in the strip is keyed by its token (CombatStrip.place_key)
  creatureTokens() {
    return [...document.querySelectorAll(`${PORTRAIT}[data-group-key^="token-"]`)].map(this.tokenOfPortrait)
  }

  tokenOfPortrait = (portrait) => {
    const key = portrait.dataset.groupKey
    if (key.startsWith("token-")) return Number(key.replace("token-", ""))

    return key === this.playingKeyValue ? this.playingTokenValue : null
  }
}

const PORTRAIT = "button[data-combat-strip-target=portrait]"
const DIALOG_ID = "game-room-action-window"
const FRAME = "game-room-action-window-frame"
const TOKEN_PLACEHOLDER = "__TOKEN__"
