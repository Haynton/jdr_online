import { Controller } from "@hotwired/stimulus"

// The conditions on the card of one fighter (game_rooms/_fighter_status), added from their window and removed by a
// click. The same card is in a quick sheet of the strip of the fighters and in the panel « Ma fiche », which is out of
// the strip: it tells the strip by an event (the window of the conditions, combat_strip_controller.js). Nothing is
// saved, nothing reaches the others: it all stays in this page (the hit points are saved, TokenHitPoints)
export default class extends Controller {
  static targets = ["conditions"]
  static values = { name: String }

  // The window of the conditions belongs to the strip: it adds the condition picked to this card
  openConditions(event) {
    this.dispatch("open-conditions", {
      detail: { name: this.nameValue, list: this.conditionsTarget, opener: event.currentTarget }
    })
  }

  removeCondition(event) {
    event.currentTarget.remove()
  }
}
