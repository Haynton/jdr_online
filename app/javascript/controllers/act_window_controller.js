import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// The card of the actions above the game master's card. A creature plays: its card opens by itself, and again at its
// portrait in the order once closed (closed, it stays so for that turn). A player left the reach of creatures: « Attaquer »
// of the gold card (game_rooms/_make_react) opens the creature with its window « Attaquer », the player aimed. The strip
// is sent again at each turn: what follows the turn is kept here
let followsTheTurn = false
let closedOnItsTurn = null
let lastPlayingToken = null

export default class extends Controller {
  static values = {
    url: String, attackUrl: String, attackFrame: String, playingToken: Number, playerPlays: Boolean, playingKey: String
  }

  connect() {
    this.dialog = document.getElementById(DIALOG_ID)
    this.noteClosed = () => this.closed()
    this.dialog?.addEventListener("close", this.noteClosed)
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
      followsTheTurn = false
      closedOnItsTurn = null
      lastPlayingToken = null
    })
  }

  // « Attaquer » of the game master's card of a reaction (game_rooms/_make_react): its window « Attaquer » alone, its
  // melee attacks only, in the middle of the screen (Anthony, 9 December: not its card, which stays open out of its turn)
  answer({ params: { creature } }) {
    const url = `${this.attackUrlValue.replace(TOKEN_PLACEHOLDER, creature)}?opportunity=1`
    Turbo.visit(url, { frame: this.attackFrameValue })
  }

  // The card of the creature that plays, closed by the game master: not opened again by itself on that turn
  closed() {
    if (this.shownToken() === this.playingTokenValue && !this.playerPlaysValue) closedOnItsTurn = this.playingTokenValue
  }

  // Listened in the capture phase, before the portrait opens the sheet: the creature that plays opens its window of
  // actions instead
  pickPortrait(event) {
    const portrait = event.target.closest?.(PORTRAIT)
    if (portrait && this.reopensThePlayingCreature(portrait)) this.openPlaying(event)
  }

  reopensThePlayingCreature(portrait) {
    return !this.playerPlaysValue && portrait.dataset.groupKey === this.playingKeyValue &&
      !(this.dialog?.open && this.shownToken() === this.playingTokenValue)
  }

  openPlaying(event) {
    event.stopPropagation()
    closedOnItsTurn = null
    this.openFor(this.playingTokenValue, { followingTheTurn: true })
  }

  // reacting: its window « Attaquer » opens with it, the player who left its reach chosen there; once the card is
  // there, which it is placed beside
  openFor(tokenId, { followingTheTurn = false, reacting = false } = {}) {
    if (!tokenId) return

    followsTheTurn = followingTheTurn
    if (reacting) this.openTheAttackOnceTheCardIsThere(tokenId)
    Turbo.visit(this.urlValue.replace(TOKEN_PLACEHOLDER, tokenId), { frame: FRAME })
  }

  openTheAttackOnceTheCardIsThere(tokenId) {
    document.getElementById(FRAME)?.addEventListener("turbo:frame-load", () => {
      Turbo.visit(this.attackUrlValue.replace(TOKEN_PLACEHOLDER, tokenId), { frame: this.attackFrameValue })
    }, { once: true })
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
}

const PORTRAIT = "button[data-combat-strip-target=portrait]"
const DIALOG_ID = "game-room-action-window"
const FRAME = "game-room-action-window-frame"
const TOKEN_PLACEHOLDER = "__TOKEN__"
