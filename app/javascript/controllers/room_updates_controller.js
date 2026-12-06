import { Controller } from "@hotwired/stimulus"

// A part of the game room sent again by morphing (a stream with method="morph") leaves an open window as it is: no
// window closes by itself because something changed
export default class extends Controller {
  keepOpenWindow(event) {
    if (event.detail.currentElement.matches("dialog[open]")) event.preventDefault()
  }
}
