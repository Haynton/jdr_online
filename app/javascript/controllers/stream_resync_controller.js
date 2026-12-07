import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { tableLanguageHeaders } from "table_language"

// A live stream of the game room loses what is sent while its connection is down: once all of them are connected again,
// the page asks the room again (RoomResync). Never at the first connection: the page has just been rendered
export default class extends Controller {
  static values = { url: String }

  connect() {
    this.hasConnectedOnce = this.allConnected()
    this.observer = new MutationObserver(() => this.followTheStreams())
    this.observer.observe(this.element, { subtree: true, attributes: true, attributeFilter: ["connected"] })
  }

  disconnect() {
    this.observer.disconnect()
  }

  followTheStreams() {
    if (!this.allConnected()) {
      if (this.hasConnectedOnce) this.wasDropped = true
      return
    }

    this.hasConnectedOnce = true
    if (!this.wasDropped) return

    this.wasDropped = false
    this.askAgain()
  }

  allConnected() {
    return [...this.element.querySelectorAll("turbo-cable-stream-source")].every((stream) => stream.hasAttribute("connected"))
  }

  async askAgain() {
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
