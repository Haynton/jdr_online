import { Controller } from "@hotwired/stimulus"

// The window where the game master asks a roll (game_rooms/_roll_request_dialog). Opened by any button marked
// data-roll-request-opener: « Demander un jet » asks the whole table, « Jet » under a player that player alone
// (data-participation-id). Shows the fields of the section chosen (the others are disabled, never sent), keeps
// « Toute la table » in step with the players, steps the numbers, and closes once the request is sent
export default class extends Controller {
  static targets = ["form", "everyone", "player", "panel", "difficulty", "mode", "audienceHelp", "audienceHelps", "submit"]

  openFrom(event) {
    const opener = event.target.closest("[data-roll-request-opener]")
    if (!opener) return

    const { participationId } = opener.dataset
    this.playerTargets.forEach((player) => {
      player.checked = !participationId || player.value === participationId
    })
    this.choosePlayer()
    this.element.showModal()
    this.element.focus()
  }

  close() {
    this.element.close()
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

  choosePlayer() {
    const chosen = this.playerTargets.filter((player) => player.checked)
    this.everyoneTarget.checked = chosen.length === this.playerTargets.length
    this.submitTarget.disabled = chosen.length === 0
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

  toggleDifficulty(event) {
    this.difficultyTarget.disabled = event.target.checked
  }

  step(event) {
    const input = event.currentTarget.parentElement.querySelector("input")
    if (input.disabled) return

    if (Number(event.currentTarget.dataset.step) > 0) input.stepUp()
    else input.stepDown()
    input.dispatchEvent(new Event("change", { bubbles: true }))
  }

  chooseAudience(event) {
    const help = this.audienceHelpsTarget.content.querySelector(`[data-audience="${event.target.value}"]`)
    this.audienceHelpTarget.textContent = help.textContent
  }
}
