import { Controller } from "@hotwired/stimulus"

// The window « Attaquer » of a creature, for the game master (game_tables/board_tokens/attack_rolls/new): « Dégâts »
// only for an attack with dice to roll; the characters of the players lit on the board, the one chosen aimed at from
// the creature (turn-attack:aim, read by room_board_controller.js, as turn_attack_form_controller.js does for a
// player), and a token lit clicked on the board chosen here (room-board:aim-token). Closed, the board shows nothing
export default class extends Controller {
  static targets = ["damage"]
  static values = { attacker: Number }

  connect() {
    this.showDamage()
    this.tellTheBoard()
  }

  disconnect() {
    this.tellTheBoard({ reachable: [], chosen: null })
  }

  chooseAttack() {
    this.showDamage()
  }

  chooseTarget() {
    this.tellTheBoard()
  }

  aimFromBoard({ detail: { tokenId } }) {
    const input = this.targetInputs().find((target) => Number(target.value) === tokenId)
    if (!input) return

    input.checked = true
    this.chooseTarget()
  }

  showDamage() {
    const attack = this.element.querySelector("input[name=attack]:checked")
    this.damageTarget.disabled = attack?.dataset.damage !== "true"
  }

  tellTheBoard(aim = this.currentAim()) {
    window.dispatchEvent(new CustomEvent("turn-attack:aim", { detail: { attacker: this.attackerValue, ...aim } }))
  }

  currentAim() {
    const targets = this.targetInputs()
    const chosen = targets.find((input) => input.checked)
    return { reachable: targets.map((input) => Number(input.value)), chosen: chosen ? Number(chosen.value) : null }
  }

  targetInputs() {
    return [...this.element.querySelectorAll("input[name=target]")]
  }
}
