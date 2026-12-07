import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { tableLanguageHeaders } from "table_language"

// A stream of the game room asks for the messages it missed (table_stream_source.js); when they are no longer kept,
// the page asks for the room again (RoomResync)
export default class extends Controller {
  static values = { url: String }

  async askAgain(event) {
    event.preventDefault()
    const url = `${this.urlValue}?${this.shownPieces()}`
    const response = await fetch(url, { headers: { Accept: "text/vnd.turbo-stream.html", ...tableLanguageHeaders() } }).catch(() => null)
    if (response?.ok) Turbo.renderStreamMessage(await response.text())
  }

  // What the page shows, told by its elements (data-resync-name, data-resync-value): the last one of a name wins
  shownPieces() {
    const shown = new URLSearchParams()
    document.querySelectorAll("[data-resync-name]").forEach((element) => {
      shown.set(element.dataset.resyncName, element.dataset.resyncValue)
    })
    return shown
  }
}
