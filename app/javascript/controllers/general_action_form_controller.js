import { Controller } from "@hotwired/stimulus"

// The window « Actions » (game_tables/board_tokens/general_actions/new): « Faire » goes once an action is chosen; the
// improvised one needs its words, its field open only while it is chosen
export default class extends Controller {
  static targets = ["text", "submit"]

  choose(event) {
    const improvised = event.target.value === "improvised"
    if (this.hasTextTarget) {
      this.textTarget.disabled = !improvised
      if (improvised) this.textTarget.focus()
    }
    this.updateSubmit(improvised)
  }

  write() {
    this.updateSubmit(true)
  }

  updateSubmit(improvised) {
    this.submitTarget.disabled = improvised && this.textTarget.value.trim() === ""
  }
}
