import { Controller } from "@hotwired/stimulus"
import { confirmWithDialog } from "confirm_dialog"

export default class extends Controller {
  static values = { question: String }

  async ask({ target: checkbox }) {
    if (!checkbox.checked) return
    if (!(await confirmWithDialog(this.questionValue, this.element))) checkbox.checked = false
  }
}
