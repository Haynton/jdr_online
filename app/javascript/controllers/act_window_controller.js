import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// The card of the actions above the game master's card. A creature plays: its card opens by itself, and again at its
// portrait in the order once closed (closed, it stays so for that turn). A player left the reach of creatures:
// « Faire réagir » opens the card of the creature with « Attaquer », the player aimed; of several, it lights them on the
// board until one is picked, by its token or its portrait. The strip is sent again at each turn: the choice is kept here
let reactingChosen = false
let reactingCreatures = []
let followsTheTurn = false
let closedOnItsTurn = null
let lastPlayingToken = null

export default class extends Controller {
  static targets = ["opener", "hint"]
  static values = {
    url: String, attackUrl: String, attackFrame: String, playingToken: Number, playerPlays: Boolean, playingKey: String
  }

  connect() {
    this.dialog = document.getElementById(DIALOG_ID)
    this.noteClosed = () => this.closed()
    this.dialog?.addEventListener("close", this.noteClosed)
    this.setOpener("aria-expanded", String(Boolean(this.dialog?.open)))
    if (reactingChosen) this.react(this.playerPlaysValue && reactingCreatures.length > 0)
    this.followTheTurn()
  }

  // The strip of the turns is sent again at each turn (a new one connects at once); gone for good, the turns have
  // ended: the card of the creature closes with them, and what was kept for the turns is forgotten
  disconnect() {
    this.dialog?.removeEventListener("close", this.noteClosed)
    const dialog = this.dialog
    setTimeout(() => {
      if (document.querySelector("[data-controller~='act-window']")) return

      dialog?.close()
      reactingChosen = false
      reactingCreatures = []
      followsTheTurn = false
      closedOnItsTurn = null
      lastPlayingToken = null
    })
  }

  // « Faire réagir », with the creatures that may strike the player who plays
  toggle({ params: { creatures = [] } }) {
    if (this.dialog?.open || reactingChosen) return this.closeAll()
    if (creatures.length === 1) return this.openFor(creatures[0], { reacting: true })

    reactingCreatures = creatures
    this.react(true)
  }

  // Échap leaves the choice of the creature that reacts; the window of the actions closes by itself (frame-dialog).
  // The Escape used here never asks to leave the room (game_room_panels_controller.js#askToLeave)
  close(event) {
    if (!reactingChosen || document.querySelector("dialog[open]")) return

    event.preventDefault()
    this.react(false)
    if (this.hasOpenerTarget) this.openerTarget.focus()
  }

  // The card of the creature that plays, closed by the game master: not opened again by itself on that turn
  closed() {
    this.setOpener("aria-expanded", "false")
    if (this.shownToken() === this.playingTokenValue && !this.playerPlaysValue) closedOnItsTurn = this.playingTokenValue
  }

  closeAll() {
    this.dialog?.close()
    if (reactingChosen) this.react(false)
  }

  // A creature lit on the board, clicked
  pickOnBoard({ detail: { tokenId } }) {
    if (!reactingChosen || !reactingCreatures.includes(tokenId)) return

    this.openFor(tokenId, { reacting: true })
  }

  // Listened in the capture phase, before the portrait opens the sheet: a creature of the fight or the player who plays
  // opens their window of actions instead; any other portrait ends the choice and opens its sheet
  pickPortrait(event) {
    const portrait = event.target.closest?.(PORTRAIT)
    if (portrait && this.reopensThePlayingCreature(portrait)) return this.openPlaying(event)
    if (!reactingChosen || !portrait) return

    const tokenId = this.tokenOfPortrait(portrait)
    if (!reactingCreatures.includes(tokenId)) return this.react(false)

    event.stopPropagation()
    this.openFor(tokenId, { reacting: true })
  }

  reopensThePlayingCreature(portrait) {
    return !reactingChosen && !this.playerPlaysValue && portrait.dataset.groupKey === this.playingKeyValue &&
      !(this.dialog?.open && this.shownToken() === this.playingTokenValue)
  }

  openPlaying(event) {
    event.stopPropagation()
    closedOnItsTurn = null
    this.openFor(this.playingTokenValue, { followingTheTurn: true })
  }

  // reacting: its window « Attaquer » opens with it, the player who left its reach chosen there
  openFor(tokenId, { followingTheTurn = false, reacting = false } = {}) {
    if (!tokenId) return

    followsTheTurn = followingTheTurn
    this.react(false)
    this.setOpener("aria-expanded", "true")
    Turbo.visit(this.urlValue.replace(TOKEN_PLACEHOLDER, tokenId), { frame: FRAME })
    if (reacting) Turbo.visit(this.attackUrlValue.replace(TOKEN_PLACEHOLDER, tokenId), { frame: this.attackFrameValue })
  }

  // A creature plays: its card, unless the game master closed it on its turn, or keeps another one open while the
  // turn has not passed; a player plays now, the card of the creature that played closes
  followTheTurn() {
    const newTurn = lastPlayingToken !== this.playingTokenValue
    lastPlayingToken = this.playingTokenValue
    if (this.playerPlaysValue) {
      if (newTurn && followsTheTurn && this.dialog?.open) this.dialog.close()
      return
    }
    const shownAlready = this.shownToken() === this.playingTokenValue
    if (this.dialog?.open && (shownAlready || !newTurn)) return
    if (closedOnItsTurn === this.playingTokenValue) return

    this.openFor(this.playingTokenValue, { followingTheTurn: true })
  }

  shownToken() {
    return Number(document.getElementById(FRAME)?.dataset.tokenId)
  }

  // « Faire réagir » exists only while a creature may strike the player who plays
  setOpener(attribute, value) {
    if (this.hasOpenerTarget) this.openerTarget.setAttribute(attribute, value)
  }

  react(reacting) {
    const wasReacting = reactingChosen
    reactingChosen = reacting
    this.hintTarget.hidden = !reacting
    this.setOpener("aria-pressed", String(reacting))
    if (!reacting) reactingCreatures = []
    if (reacting || wasReacting) this.lightTheCreatures(reacting ? reactingCreatures : [])
  }

  // The rings of the board's aim (room_board_controller.js#aim), breathing; an empty list takes them away
  lightTheCreatures(reachable) {
    window.dispatchEvent(new CustomEvent("turn-attack:aim", {
      detail: { attacker: null, reachable, chosen: null, calling: true }
    }))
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
