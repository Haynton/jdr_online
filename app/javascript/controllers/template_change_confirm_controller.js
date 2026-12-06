import { Controller } from "@hotwired/stimulus"
import { confirmWithDialog } from "confirm_dialog"

const ARROW_KEYS = ["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"]

// Another template removes what was prepared for the table (SheetTemplateChoice): asked before the choice reaches the
// form (auto_submit_controller.js in the settings). With the arrows, asked once the card is kept, not at each one passed
export default class extends Controller {
  static values = { question: String }

  connect() {
    this.chosen = this.checkedTemplate()
    this.form = this.element.closest("form")
    this.askBeforeSending = (event) => this.askOnSubmit(event)
    this.form?.addEventListener("submit", this.askBeforeSending)
  }

  disconnect() {
    this.form?.removeEventListener("submit", this.askBeforeSending)
  }

  ask(event) {
    if (this.passing || !this.isTemplate(event.target)) return

    event.stopPropagation()
    if (!this.movedByKeys) this.confirm()
  }

  followKeys(event) {
    if (!this.isTemplate(event.target)) return
    if (ARROW_KEYS.includes(event.key)) {
      this.movedByKeys = true
      return
    }
    if (!["Enter", " "].includes(event.key) || !this.pending()) return

    event.preventDefault()
    this.confirm()
  }

  leaveTheRow(event) {
    if (!this.element.contains(event.relatedTarget) && this.pending()) this.confirm()
  }

  // The language changed: the template of the other language it unchecked is no longer the one to come back to
  forgetUnchecked() {
    if (!this.chosen?.checked) this.chosen = null
  }

  askOnSubmit(event) {
    if (!this.pending()) return

    event.preventDefault()
    this.confirm().then((confirmed) => { if (confirmed) this.form.requestSubmit() })
  }

  async confirm() {
    this.movedByKeys = false
    if (this.asking) return false

    this.asking = true
    const picked = this.checkedTemplate()
    const confirmed = await confirmWithDialog(this.questionValue, this.element, picked)
    this.asking = false
    if (!confirmed) {
      this.giveTheChoiceBack(picked)
      return false
    }
    this.chosen = picked
    this.passing = true
    picked.dispatchEvent(new Event("change", { bubbles: true }))
    this.passing = false
    return true
  }

  giveTheChoiceBack(picked) {
    if (this.chosen) {
      this.chosen.checked = true
    } else {
      picked.checked = false
    }
  }

  pending() {
    const picked = this.checkedTemplate()
    return !this.asking && picked !== null && picked !== this.chosen
  }

  checkedTemplate() {
    return this.element.querySelector("input[type=radio][name$='[sheet_template_id]']:checked")
  }

  isTemplate(element) {
    return element.name?.endsWith("[sheet_template_id]")
  }
}
