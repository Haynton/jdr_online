import { Controller } from "@hotwired/stimulus"

// The window « Attaquer » of a creature, for the game master (game_tables/board_tokens/attack_rolls/_choose): the
// characters of the players the attack chosen reaches, the others greyed (decision of Anthony, 5 December), the targets
// of the other attacks hidden and left out of the form (disabled), as turn_attack_form_controller.js does for a player.
// Changing the attack chooses the nearest it reaches; « Toucher » waits for a target within reach when there is one on
// the board. The board lights them, the one chosen aimed at from the creature (turn-attack:aim, read by
// room_board_controller.js); a token lit clicked on the board is chosen here (room-board:aim-token). Closed, the board
// shows nothing
export default class extends Controller {
  static targets = ["panel", "submit"]
  static values = { attacker: Number }

  connect() {
    this.tellTheBoard()
  }

  disconnect() {
    this.tellTheBoard({ reachable: [], chosen: null })
  }

  chooseAttack(event) {
    const attack = event.target.value
    this.panelTargets.forEach((panel) => {
      const chosen = panel.dataset.attack === attack
      panel.hidden = !chosen
      panel.classList.remove("hidden")
      panel.querySelectorAll("input").forEach((input) => {
        input.disabled = !chosen || input.dataset.reachable !== "true"
        input.checked = false
      })
    })
    const nearest = this.reachableInputs()[0]
    if (nearest) nearest.checked = true
    this.submitTarget.disabled = this.targetInputs().length > 0 && !nearest
    this.tellTheBoard()
  }

  chooseTarget() {
    this.submitTarget.disabled = false
    this.tellTheBoard()
  }

  // Told by the board: a character clicked, chosen if the attack reaches it
  aimFromBoard({ detail: { tokenId } }) {
    const input = this.reachableInputs().find((target) => Number(target.value) === tokenId)
    if (!input) return

    input.checked = true
    this.chooseTarget()
  }

  tellTheBoard(aim = this.currentAim()) {
    window.dispatchEvent(new CustomEvent("turn-attack:aim", { detail: { attacker: this.attackerValue, ...aim } }))
  }

  currentAim() {
    const reachable = this.reachableInputs()
    const chosen = reachable.find((input) => input.checked)
    return { reachable: reachable.map((input) => Number(input.value)), chosen: chosen ? Number(chosen.value) : null }
  }

  reachableInputs() {
    return this.targetInputs().filter((input) => !input.disabled)
  }

  // The characters of the attack chosen (its panel shown)
  targetInputs() {
    const panel = this.panelTargets.find((candidate) => !candidate.hidden && !candidate.classList.contains("hidden"))
    return panel ? [...panel.querySelectorAll("input[name=target]")] : []
  }
}
