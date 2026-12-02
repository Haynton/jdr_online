import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { tableLanguageHeaders } from "table_language"

// The live streams of the game room (turbo-cable-stream-source, marked « connected » by turbo-rails while they are)
// lose what is sent while their connection is down. Once all of them are connected again, the page asks the server
// for what the turn by turn shows it (the strip, the window of the roll, the initiative of the panel « Dés »). The
// first connection, when the page opens, asks for nothing: the page has just been rendered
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
    const response = await fetch(this.urlValue, { headers: { Accept: "text/vnd.turbo-stream.html", ...tableLanguageHeaders() } }).catch(() => null)
    if (response?.ok) Turbo.renderStreamMessage(await response.text())
  }
}
