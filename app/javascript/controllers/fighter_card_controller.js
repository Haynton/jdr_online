import { Controller } from "@hotwired/stimulus"

// « Ajouter un état » on the card of one fighter (game_rooms/_fighter_status). The same card is in a quick sheet of the
// strip of the fighters and in the panel « Ma fiche », which is out of the strip: it tells the strip by an event (the
// window of the conditions, combat_strip_controller.js), with the address that saves the condition picked
// (FighterConditions; the list is replaced by the answer and on every page that shows it) and its character, never
// offered as the source of its own condition
export default class extends Controller {
  static values = { name: String, characterId: Number, conditionsUrl: String }

  openConditions(event) {
    this.dispatch("open-conditions", {
      detail: {
        name: this.nameValue, characterId: this.characterIdValue, url: this.conditionsUrlValue,
        opener: event.currentTarget
      }
    })
  }
}
