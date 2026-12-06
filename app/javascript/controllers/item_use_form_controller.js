import { Controller } from "@hotwired/stimulus"

// The window « Objets » (game_tables/board_tokens/item_uses/new): « Utiliser » goes once an item is chosen
export default class extends Controller {
  static targets = ["submit"]

  choose() {
    this.submitTarget.disabled = false
  }
}
