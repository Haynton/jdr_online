import { Controller } from "@hotwired/stimulus"

// The field of the username of a player to invite (decision of 29 November): as soon as it gets the focus, a list
// opens under it with the friends of the game master, each with their avatar and a button « Inviter »; while typing,
// it narrows, then shows the other players whose username begins with the text. The list is drawn by the server
// (game_tables/player_suggestions/_list). Without JavaScript, the username is typed in full and sent by the button
// beside the field. A short pause after the last key before asking the server
const typingPause = 200

export default class extends Controller {
  static targets = ["input", "list"]
  static values = { url: String, backTo: String }

  disconnect() {
    clearTimeout(this.typingTimer)
    this.request?.abort()
  }

  suggest() {
    clearTimeout(this.typingTimer)
    this.typingTimer = setTimeout(() => this.fetchSuggestions(), typingPause)
  }

  async fetchSuggestions() {
    this.request?.abort()
    this.request = new AbortController()
    const suggestionsUrl = new URL(this.urlValue, window.location.origin)
    suggestionsUrl.searchParams.set("query", this.inputTarget.value.trim())
    if (this.backToValue) suggestionsUrl.searchParams.set("back_to", this.backToValue)

    try {
      const response = await fetch(suggestionsUrl, { headers: { Accept: "text/html" }, signal: this.request.signal })
      if (response.ok) this.show(await response.text())
    } catch {
      // Stopped by a newer request, or no network: the field still sends the username typed in full
    }
  }

  show(html) {
    this.listTarget.innerHTML = html
    this.listTarget.hidden = false
    this.inputTarget.setAttribute("aria-expanded", "true")
  }

  close() {
    this.listTarget.hidden = true
    this.inputTarget.setAttribute("aria-expanded", "false")
  }

  closeWithEscape(event) {
    if (this.listTarget.hidden) return

    this.close()
    this.inputTarget.focus()
    event.preventDefault()
  }

  // The focus or a click left the field and its list. Safari never focuses a clicked button: pressing « Inviter »
  // gave the focus to the window around (the <dialog> of the settings of a table, tabindex="-1"), the list closed
  // before the click reached its button (Anthony's report). A focus that goes to an element around the list has not
  // left it
  closeFromOutside(event) {
    if (this.element.contains(event.target)) return
    if (event.type === "focusin" && event.target.contains(this.element)) return

    this.close()
  }
}
