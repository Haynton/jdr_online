import { Controller } from "@hotwired/stimulus"

// The tile « À la main » of the panel « Dés »: its window takes the die, the count, the bonus and the mode chosen in
// the form, and makes one field for the face of each die (the dice a mode rolls, two for an advantage), between 1
// and the faces of the die. They are sent with the form by « Lancer avec ces valeurs », then taken away when the
// window closes, so that « Lancer » never carries them. The server checks them again
export default class extends Controller {
  static targets = ["dialog", "fields", "fieldTemplate", "notation", "opener"]
  static values = { dieLabel: String }

  connect() {
    this.closeAfterRoll = () => this.close()
    this.element.form.addEventListener("turbo:submit-end", this.closeAfterRoll)
  }

  disconnect() {
    this.element.form.removeEventListener("turbo:submit-end", this.closeAfterRoll)
  }

  open() {
    const { sides, count, bonus } = this.chosenRoll()
    this.notationTarget.textContent = `${count}d${sides}${bonus > 0 ? `+${bonus}` : bonus < 0 ? bonus : ""}`
    this.fieldsTarget.replaceChildren(...Array.from({ length: this.typedDiceCount(count) }, (_, index) =>
      this.faceField(index + 1, sides)))
    this.dialogTarget.showModal()
    this.fieldsTarget.querySelector("input")?.focus()
  }

  close() {
    if (this.dialogTarget.open) this.dialogTarget.close()
  }

  // On every closing (Escape, Cancel, after the roll): no face field stays in the form. The focus goes back to the
  // tile without its ring (Anthony's report: given back by the window, it showed one after a click)
  clear() {
    this.fieldsTarget.replaceChildren()
    this.openerTarget.focus({ focusVisible: false })
  }

  chosenRoll() {
    const form = this.element.form
    return {
      sides: Number(form.querySelector("input[name='dice_roll[sides]']:checked")?.value),
      count: Number(form.elements["dice_roll[count]"].value),
      bonus: Number(form.elements["dice_roll[bonus]"].value)
    }
  }

  // A mode of the template (advantage) rolls its own dice instead of the count
  typedDiceCount(count) {
    const mode = this.element.form.querySelector("input[name='dice_roll[mode]']:checked")
    return Number(mode?.dataset.dice) || count
  }

  faceField(number, sides) {
    const field = this.fieldTemplateTarget.content.firstElementChild.cloneNode(true)
    const input = field.querySelector("input")
    const label = field.querySelector("label")
    input.id = `dice-roll-face-${number}`
    input.max = sides
    label.htmlFor = input.id
    label.textContent = this.dieLabelValue.replace("NUMBER", number)
    return field
  }
}
