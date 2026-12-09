import { Controller } from "@hotwired/stimulus"

// What a small window of the turn folds away because it is seldom chosen (« Bonus… » of « Attaquer »: a die added,
// a bonus of the situation). Folded as the window opens by the CSS (scripted:hidden), never by this controller;
// the opener says what a click will do (« Bonus… », then « Moins »)
export default class extends Controller {
  static targets = ["part", "opener", "openerLabel"]
  static values = { moreLabel: String, lessLabel: String }

  toggle() {
    const opening = this.partTarget.classList.contains("scripted:hidden")
    this.partTarget.classList.toggle("scripted:hidden", !opening)
    this.openerTarget.setAttribute("aria-expanded", opening)
    this.openerLabelTarget.textContent = opening ? this.lessLabelValue : this.moreLabelValue
  }
}
