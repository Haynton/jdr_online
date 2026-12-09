import { Controller } from "@hotwired/stimulus"

// The window where the game master asks a roll (game_rooms/_roll_request_dialog). Opened by any button marked
// data-roll-request-opener: « Demander un jet » asks the whole table, « Jet » under a player that player alone
// (data-participation-id), the creatures of the board below them. Offers the difficulties of the table (RollRequests::Difficulties), shows the fields of the section chosen (the others are disabled, never sent), keeps
// « Toute la table » in step with the players, steps the numbers, and closes once the request is sent
export default class extends Controller {
  static targets = ["everyone", "player", "creature", "panel", "difficulty", "noDifficulty", "offer", "reloaded", "mode", "submit", "damage", "halfOnSuccess", "actionSpent", "actionSpentChip", "origin", "originChip", "originName"]

  openFrom(event) {
    const opener = event.target.closest("[data-roll-request-opener]")
    if (!opener) return

    const { participationId, creatureDifficulty, creatureName, actorTokenId, playerTurn, originTokenId, originName } =
      opener.dataset
    this.playerTargets.forEach((player) => {
      player.checked = !participationId || player.value === participationId
    })
    this.openedOnAPlayerTurn = playerTurn !== undefined
    this.offerTheOrigin(originTokenId, originName, !this.openedOnAPlayerTurn)
    this.choosePlayer()
    this.clearTheDamage()
    this.offerTheActionOf(actorTokenId)
    this.startWithoutDifficulty()
    if (creatureDifficulty) this.setDifficulty(creatureDifficulty, creatureName)
    this.loadFrames()
    this.element.showModal()
    this.element.focus()
  }

  // The creatures of the board and the difficulties of the table, as they are now
  loadFrames() {
    this.reloadedTargets.forEach((frame) => {
      if (frame.src) frame.reload()
      else frame.src = frame.dataset.src
    })
  }

  // No difficulty until the game master sets one: a result is never judged against a number they did not choose
  startWithoutDifficulty() {
    this.noDifficultyTarget.checked = true
    this.difficultyTarget.disabled = true
    this.followTheDifficulty()
    this.chosenOfferName = null
    this.markOffers()
  }

  clearTheDamage() {
    if (!this.hasDamageTarget) return

    this.damageTarget.value = ""
    this.halfOnSuccessTarget.checked = true
  }

  // Opened from the card of a creature's turn: its action spent with the damage, chosen at first
  offerTheActionOf(tokenId) {
    if (!this.hasActionSpentTarget) return

    this.actionSpentTarget.value = tokenId || ""
    this.actionSpentTarget.checked = true
    this.actionSpentChipTarget.hidden = !tokenId
    this.actionSpentChipTarget.classList.remove("hidden")
  }

  // Opened from the card of a turn: who causes the roll, chosen at first on a creature's turn (RollRequests::Origin)
  offerTheOrigin(tokenId, name, chosen) {
    this.originTarget.value = tokenId || ""
    this.originTarget.checked = Boolean(tokenId) && chosen
    this.originNameTarget.textContent = name || ""
    this.originChipTarget.classList.toggle("hidden", !tokenId)
  }

  // A damage needs a difficulty, that says who fails: without one, it is neither asked nor sent
  followTheDifficulty() {
    if (!this.hasDamageTarget) return

    const off = this.difficultyTarget.disabled
    this.damageTarget.disabled = off
    this.halfOnSuccessTarget.disabled = off
    if (this.hasActionSpentTarget) this.actionSpentTarget.disabled = off || !this.actionSpentTarget.value
  }

  takeDifficulty(event) {
    const { difficulty, offerName } = event.currentTarget.dataset
    this.setDifficulty(difficulty, offerName)
  }

  setDifficulty(value, offerName = null) {
    this.useDifficulty()
    this.chosenOfferName = offerName
    this.difficultyTarget.value = value
    this.markOffers()
  }

  // Opened from the card of a player's turn after their spell (data-just-cast, RollRequests::SpellJustCast): its DC,
  // nobody chosen, for the creatures it touches; unless the game master already chose a difficulty
  takeTheSpellJustCast() {
    const offer = this.offerTargets.find((candidate) => candidate.hasAttribute("data-just-cast"))
    if (this.openedOnAPlayerTurn && offer && this.difficultyTarget.disabled) {
      this.playerTargets.forEach((player) => { player.checked = false })
      this.choosePlayer()
      this.setDifficulty(offer.dataset.difficulty, offer.dataset.offerName)
      this.originTarget.checked = Boolean(this.originTarget.value)
    }
    this.openedOnAPlayerTurn = false
    this.markOffers()
  }

  // The offer taken, while the number is still its own: another character with the same difficulty stays unmarked
  markOffers() {
    const chosen = this.difficultyTarget.disabled ? null : this.difficultyTarget.value
    this.offerTargets.forEach((offer) => {
      const taken = offer.dataset.difficulty === chosen && offer.dataset.offerName === this.chosenOfferName
      offer.setAttribute("aria-pressed", String(taken))
    })
  }

  close() {
    this.element.close()
  }

  notePointer() {
    this.choosingWithPointer = true
  }

  noteKeyboard() {
    this.choosingWithPointer = false
  }

  // A choice clicked gives the focus back to the window: Safari marked the hidden radio clicked as focused by the
  // keyboard, and its ring stayed on the tab. The keyboard keeps it, to move with the arrows
  leaveChoiceFromPointer(event) {
    if (this.choosingWithPointer && event.target.matches("input[type=radio], input[type=checkbox]")) {
      this.element.focus({ preventScroll: true })
    }
  }

  // A click on the backdrop lands on the window itself
  closeOnBackdrop(event) {
    if (event.target === this.element) this.close()
  }

  closeAfterSending(event) {
    if (event.detail.success) this.close()
  }

  chooseEveryone() {
    this.playerTargets.forEach((player) => {
      player.checked = this.everyoneTarget.checked
    })
    this.choosePlayer()
  }

  // A name clicked while the whole table is chosen asks that player alone: unchecking it would ask all the others
  choosePlayer(event) {
    const clicked = event?.target
    if (this.playerTargets.includes(clicked) && this.everyoneTarget.checked && this.playerTargets.length > 1) {
      this.playerTargets.forEach((player) => {
        player.checked = player === clicked
      })
    }
    const chosen = this.playerTargets.filter((player) => player.checked)
    const chosenCreatures = this.creatureTargets.filter((creature) => creature.checked)
    this.everyoneTarget.checked = chosen.length > 0 && chosen.length === this.playerTargets.length
    this.submitTargets.forEach((submit) => {
      submit.disabled = chosen.length + chosenCreatures.length === 0
    })
  }

  chooseKind(event) {
    const kind = event.target.value
    this.panelTargets.forEach((panel) => {
      const shown = panel.dataset.kind === kind
      panel.classList.toggle("hidden", !shown)
      panel.querySelectorAll("input").forEach((input) => {
        input.disabled = !shown
      })
    })
    const shownPanel = this.panelTargets.find((panel) => panel.dataset.kind === kind)
    const fieldChoices = [...shownPanel.querySelectorAll("input[type=radio]")]
    if (fieldChoices.length && !fieldChoices.some((choice) => choice.checked)) fieldChoices[0].checked = true
    this.changeCount()
  }

  // A mode (advantage) rolls a single die: off while several free dice are asked
  changeCount() {
    const countField = this.element.querySelector("input[name='roll_request[count]']")
    const severalDice = !countField.disabled && Number(countField.value) > 1
    this.modeTargets.forEach((mode) => {
      mode.disabled = severalDice && mode.value !== ""
      if (severalDice) mode.checked = mode.value === ""
    })
  }

  useDifficulty() {
    this.noDifficultyTarget.checked = false
    this.difficultyTarget.disabled = false
    this.followTheDifficulty()
  }

  toggleDifficulty(event) {
    this.difficultyTarget.disabled = event.target.checked
    this.followTheDifficulty()
    this.markOffers()
  }

  step(event) {
    const input = event.currentTarget.parentElement.querySelector("input")
    if (input === this.difficultyTarget) this.useDifficulty()
    if (input.disabled) return

    if (Number(event.currentTarget.dataset.step) > 0) input.stepUp()
    else input.stepDown()
    input.dispatchEvent(new Event("change", { bubbles: true }))
    if (input === this.difficultyTarget) this.markOffers()
  }
}
