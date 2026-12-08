import { Controller } from "@hotwired/stimulus"

// The window « Actions » (game_tables/board_tokens/general_actions/new): « Faire » goes once an action is chosen; the
// improvised one needs its words, its field shown only while it is chosen. What to do now, said at the top, leaves
// once an action is chosen, or asks for the words of the improvised one
export default class extends Controller {
  static targets = ["text", "submit", "banner", "step"]

  choose(event) {
    const improvised = event.target.value === "improvised"
    if (this.hasTextTarget) {
      this.textTarget.disabled = !improvised
      this.textTarget.hidden = !improvised
      this.textTarget.classList.remove("hidden")
      if (improvised) this.textTarget.focus()
    }
    this.sayWhatToDo(improvised)
    this.updateSubmit(improvised)
  }

  write() {
    this.updateSubmit(true)
  }

  sayWhatToDo(improvised) {
    if (!this.hasBannerTarget) return

    this.bannerTarget.hidden = !improvised
    if (improvised) this.stepTarget.textContent = this.bannerTarget.dataset.describe
  }

  updateSubmit(improvised) {
    this.submitTarget.disabled = improvised && this.textTarget.value.trim() === ""
  }
}
