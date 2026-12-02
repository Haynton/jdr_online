import { Controller } from "@hotwired/stimulus"

// The selector « Langue de la partie » of the row of the templates (game_tables/_template_language_selector): shows
// the templates of the language chosen, hides the others. Hidden by a class: the pills of the origins
// (table_filter_controller.js) use the hidden attribute, and the two filters add up.
// A template chosen in the other language is no longer chosen: a table plays in the language of its template, which
// has to be the one the game master sees
export default class extends Controller {
  static targets = ["card"]

  choose({ target: { value: language } }) {
    this.cardTargets.forEach((card) => {
      const isOtherLanguage = card.dataset.locale !== language
      card.classList.toggle("hidden", isOtherLanguage)
      if (isOtherLanguage) this.unchoose(card)
    })
    // The row has changed length: card_row_controller.js updates its arrows
    this.dispatch("changed")
  }

  unchoose(card) {
    card.querySelectorAll("input[type=radio]:checked").forEach((radioButton) => {
      radioButton.checked = false
    })
  }
}
