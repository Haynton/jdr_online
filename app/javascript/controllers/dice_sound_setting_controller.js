import { Controller } from "@hotwired/stimulus"
import { diceSoundTurnedOn, turnDiceSound } from "dice_sound"

// « Son des dés », in the video and sound of the settings of the game (game_rooms/settings/_video): the knock of the
// dice of a roll on or off, kept in this browser (dice_sound.js). Inside the lines of the cameras, whose controller
// listens to every switch: the change stops here. Rendered hidden and shown here: without JavaScript, no sound
export default class extends Controller {
  connect() {
    this.element.hidden = false
    this.element.querySelector("[role=switch]").setAttribute("aria-checked", String(diceSoundTurnedOn()))
  }

  change(event) {
    event.stopPropagation()
    turnDiceSound(event.detail.checked)
  }
}
