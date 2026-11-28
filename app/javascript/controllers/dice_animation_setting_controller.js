import { Controller } from "@hotwired/stimulus"
import { diceAnimationTurnedOn, turnDiceAnimation } from "dice_animation"

// « Animation des dés », in the display of the settings of the game (game_rooms/settings/_display): the die rolling in
// the middle of the room on or off, kept in this browser (dice_animation.js), told to « Son des dés » by the event
// dice-animation:change on window. Rendered hidden and shown here: without JavaScript, no die rolls
export default class extends Controller {
  connect() {
    this.element.hidden = false
    this.element.querySelector("[role=switch]").setAttribute("aria-checked", String(diceAnimationTurnedOn()))
  }

  change(event) {
    turnDiceAnimation(event.detail.checked)
  }
}
