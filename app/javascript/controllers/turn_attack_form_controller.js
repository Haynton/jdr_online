import { Controller } from "@hotwired/stimulus"

// The window « Attaquer » (game_tables/board_tokens/weapon_attacks/new): the creatures of the weapon chosen only, the
// others left out of the form (disabled), « Attaquer » ready once a creature within reach is chosen, and what to do
// now said at the top (words: pick, change, nobody).
// The board shows them too (decision of Anthony, 4 December, as in the mock-up turn-actions.html): the creatures within
// reach of the weapon lit, the one chosen aimed at from the attacker (turn-attack:aim on window, read by
// room_board_controller.js); a creature within reach clicked on the board is chosen here (room-board:aim-token).
// Closed, the board shows nothing any more. The window of a creature (attack_rolls/_choose) uses it too; with no
// character on the board (untargeted), it rolls without a target
export default class extends Controller {
  static targets = ["panel", "submit", "step"]
  static values = { attacker: Number, words: Object, untargeted: Boolean }

  connect() {
    this.tellTheBoard()
  }

  disconnect() {
    this.tellTheBoard({ reachable: [], chosen: null })
  }

  chooseWeapon(event) {
    const line = event.target.value
    this.panelTargets.forEach((panel) => {
      const chosen = panel.dataset.line === line
      panel.hidden = !chosen
      panel.classList.remove("hidden")
      panel.querySelectorAll("input").forEach((input) => {
        input.disabled = !chosen || input.dataset.reachable !== "true"
        if (!chosen) input.checked = false
      })
    })
    this.submitTarget.disabled = !this.untargetedValue
    this.tellTheBoard()
  }

  chooseTarget() {
    this.submitTarget.disabled = false
    this.tellTheBoard()
  }

  // Told by the board: a creature clicked, chosen if the weapon reaches it
  aimFromBoard({ detail: { tokenId } }) {
    const input = this.targetInputs().find((target) => Number(target.value) === tokenId && !target.disabled)
    if (!input) return

    input.checked = true
    this.chooseTarget()
  }

  // A token moved while the window is open (the attacker came closer): its window is loaded again, the reach worked out
  // anew by the server
  followTheBoard() {
    const frame = this.element.closest("turbo-frame[src]")
    frame?.reload()
  }

  tellTheBoard(aim = this.currentAim()) {
    this.sayWhatToDo(aim)
    window.dispatchEvent(new CustomEvent("turn-attack:aim", { detail: { attacker: this.attackerValue, ...aim } }))
  }

  sayWhatToDo({ reachable, chosen }) {
    if (!this.hasStepTarget || !reachable) return
    if (this.untargetedValue) return

    const key = reachable.length === 0 ? "nobody" : chosen ? "change" : "pick"
    this.stepTarget.textContent = this.wordsValue[key]
  }

  currentAim() {
    const reachable = this.targetInputs().filter((input) => !input.disabled)
    const chosen = reachable.find((input) => input.checked)
    return { reachable: reachable.map((input) => Number(input.value)), chosen: chosen ? Number(chosen.value) : null }
  }

  // The creatures of the weapon chosen (its panel shown)
  targetInputs() {
    const panel = this.panelTargets.find((candidate) => !candidate.hidden && !candidate.classList.contains("hidden"))
    return panel ? [...panel.querySelectorAll("input[name=target]")] : []
  }
}
