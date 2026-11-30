import { Controller } from "@hotwired/stimulus"

// The empty long texts of a section of the window of an NPC (« Réactions », « Actions légendaires »), each behind its
// button at the foot of the section (decision of 30 November): the button opens its field and leaves, the focus goes
// into the field. Hidden as the page opens by the CSS (scripted:hidden), never by this controller: nothing jumps
export default class extends Controller {
  static targets = ["field", "opener"]

  open({ currentTarget: opener, params: { key } }) {
    const field = this.fieldTargets.find((target) => target.dataset.key === key)
    if (!field) return

    field.classList.remove("scripted:hidden")
    const openers = opener.parentElement
    opener.remove()
    if (!openers.children.length) openers.remove()
    field.querySelector("textarea, input, select")?.focus()
  }
}
