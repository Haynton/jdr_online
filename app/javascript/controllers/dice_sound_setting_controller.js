import { Controller } from "@hotwired/stimulus"
import { diceSoundTurnedOn, turnDiceSound } from "dice_sound"
import { diceAnimationTurnedOn } from "dice_animation"

// « Son des dés », in the display of the settings of the game (game_rooms/settings/_display): the sound of the dice of
// a roll on or off, kept in this browser (dice_sound.js). Greyed out while « Animation des dés » is off, which
// silences the dice anyway (dice-animation:change). Rendered hidden and shown here: without JavaScript, no sound
export default class extends Controller {
  connect() {
    this.element.hidden = false
    this.switch.setAttribute("aria-checked", String(diceSoundTurnedOn()))
    this.followAnimation()
  }

  change(event) {
    turnDiceSound(event.detail.checked)
  }

  followAnimation() {
    this.switch.disabled = !diceAnimationTurnedOn()
  }

  get switch() {
    return this.element.querySelector("[role=switch]")
  }
}
