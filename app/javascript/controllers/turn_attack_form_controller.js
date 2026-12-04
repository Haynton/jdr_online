import { Controller } from "@hotwired/stimulus"

// The window « Attaquer » (game_tables/board_tokens/weapon_attacks/new): the creatures of the weapon chosen only, the
// others hidden and left out of the form (disabled), and « Attaquer » ready once a creature within reach is chosen
export default class extends Controller {
  static targets = ["panel", "submit"]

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
    this.submitTarget.disabled = true
  }

  chooseTarget() {
    this.submitTarget.disabled = false
  }
}
