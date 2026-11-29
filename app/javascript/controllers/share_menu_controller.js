import { Controller } from "@hotwired/stimulus"

// « Partager » the invitation link (decision of 29 November): one button instead of « Copier le lien » and « Envoyer
// par e-mail » side by side. On a touch screen that has it, the share sheet of the system (a messaging app,
// Discord...); elsewhere, a small menu under the button with the two ways. The button is rendered hidden and the
// menu shown inline without JavaScript (scripted: variant): its two ways stay in reach
export default class extends Controller {
  static targets = ["button", "menu"]
  static values = { title: String, url: String }

  async toggle() {
    if (this.systemShareWanted()) return this.shareWithTheSystem()

    this.menuTarget.hasAttribute("data-open") ? this.close() : this.open()
  }

  open() {
    this.menuTarget.setAttribute("data-open", "")
    this.buttonTarget.setAttribute("aria-expanded", "true")
  }

  close() {
    this.menuTarget.removeAttribute("data-open")
    this.buttonTarget.setAttribute("aria-expanded", "false")
  }

  // Escape gives the focus back to the button; a click elsewhere closes it quietly
  closeWithEscape(event) {
    if (!this.menuTarget.hasAttribute("data-open")) return

    this.close()
    this.buttonTarget.focus()
    event.preventDefault()
  }

  closeFromOutside(event) {
    if (!this.element.contains(event.target)) this.close()
  }

  systemShareWanted() {
    return typeof navigator.share === "function" && window.matchMedia("(pointer: coarse)").matches
  }

  async shareWithTheSystem() {
    try {
      await navigator.share({ title: this.titleValue, url: this.urlValue })
    } catch (error) {
      // Refused by the browser: the menu still offers the two ways. Closed without sharing: nothing to do
      if (error.name !== "AbortError") this.open()
    }
  }
}
