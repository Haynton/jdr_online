import { Controller } from "@hotwired/stimulus"

// A row that scrolls on its side, shown from its end when it does not fit: the fighters on the left of the card in
// the middle of the game room (game_rooms/_story_party), the nearest one to the card stays in sight
export default class extends Controller {
  connect() {
    this.element.scrollLeft = this.element.scrollWidth
  }
}
