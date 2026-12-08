import { Controller } from "@hotwired/stimulus"

// The window « Objets » (game_tables/board_tokens/item_uses/new): « Utiliser » goes once an item is chosen, and what to
// do now, said at the top, leaves
export default class extends Controller {
  static targets = ["submit", "banner"]

  choose() {
    this.submitTarget.disabled = false
    if (this.hasBannerTarget) this.bannerTarget.hidden = true
  }
}
