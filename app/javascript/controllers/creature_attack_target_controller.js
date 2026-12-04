import { Controller } from "@hotwired/stimulus"

// « Cible » above the attacks of a creature, on its quick sheet (game_rooms/_attack_list): the character chosen goes
// with every « Toucher » of the creature, in the field each of its forms carries (target), empty for none
export default class extends Controller {
  static targets = ["select"]

  connect() {
    this.copy()
  }

  copy() {
    this.element.querySelectorAll("input[name='target']").forEach((field) => {
      field.value = this.selectTarget.value
    })
  }
}
