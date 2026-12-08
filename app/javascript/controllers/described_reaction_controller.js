import { Controller } from "@hotwired/stimulus"

// « Autre réaction » of the window « Réaction » (game_tables/board_tokens/reactions/new): once chosen, its field shows,
// what to do now asks for the words, the d20 of the attack leaves, and « Réagir » sends them to its own address
// (formaction) once written. Another line chosen gives « Réagir » back to the attack of opportunity
// (turn_attack_form_controller.js, which runs first)
const DESCRIBED = "described"

export default class extends Controller {
  static targets = ["text", "submit", "step", "attackPart", "describePart"]
  static values = { url: String, describe: String }

  choose({ target }) {
    if (target.name !== "line") return

    const described = target.value === DESCRIBED
    this.textTarget.hidden = !described
    this.textTarget.disabled = !described
    this.attackPartTargets.forEach((part) => part.toggleAttribute("hidden", described))
    this.describePartTargets.forEach((part) => part.toggleAttribute("hidden", !described))
    if (described) return this.describe()

    this.submitTarget.removeAttribute("formaction")
  }

  write() {
    this.submitTarget.disabled = this.textTarget.value.trim() === ""
  }

  describe() {
    this.submitTarget.formAction = this.urlValue
    if (this.hasStepTarget) this.stepTarget.textContent = this.describeValue
    this.write()
    this.textTarget.focus()
  }
}
