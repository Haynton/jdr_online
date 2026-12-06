import { Controller } from "@hotwired/stimulus"
import { confirmWithDialog } from "confirm_dialog"

// Another template removes what was prepared for the table (SheetTemplateChoice): asked before the choice goes on to
// the form (auto_submit_controller.js in the settings), and the template chosen before is checked again on « Annuler »
export default class extends Controller {
  static values = { question: String }

  connect() {
    this.chosen = this.element.querySelector("input[type=radio][name$='[sheet_template_id]']:checked")
  }

  async ask(event) {
    if (this.passing || !event.target.name?.endsWith("[sheet_template_id]")) return

    event.stopPropagation()
    if (!await confirmWithDialog(this.questionValue, this.element, event.target)) {
      if (this.chosen) this.chosen.checked = true
      return
    }

    this.chosen = event.target
    this.passing = true
    event.target.dispatchEvent(new Event("change", { bubbles: true }))
    this.passing = false
  }
}
