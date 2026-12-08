import { Controller } from "@hotwired/stimulus"

// « Activer la musique » (game_rooms/_jukebox_prompt): shown while the browser keeps the music of the table silent,
// its click is the touch the browser waits for
export default class extends Controller {
  show() {
    this.element.hidden = false
  }

  hide() {
    this.element.hidden = true
  }

  allow() {
    this.dispatch("allow", { target: window, prefix: "jukebox" })
  }
}
