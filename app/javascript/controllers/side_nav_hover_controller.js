import { Controller } from "@hotwired/stimulus"

// « Déplier le menu au survol », in Paramètres › Affichage (decision of 29 November, like the bar of tools of the game
// room; off by default): kept in this browser (localStorage, key side_nav_hover, "on"; a convenience of each viewer).
// It sets the class nav-hover on <html>: the side navigation unfolds while hovered, over the page, and its button
// to unfold it goes away (nav-hover, nav-open, application.css). Must stay in sync with side_nav_preload.js.
// Rendered hidden and shown here: without JavaScript there is no hover to turn on
const STORAGE_KEY = "side_nav_hover"
const ON = "on"

export default class extends Controller {
  static targets = ["switch"]

  connect() {
    this.element.hidden = false
    this.switchTarget.querySelector("[role=switch]").setAttribute("aria-checked", String(this.read() === ON))
  }

  change(event) {
    const hoverOn = event.detail.checked
    document.documentElement.classList.toggle("nav-hover", hoverOn)
    if (hoverOn) document.documentElement.classList.remove("nav-expanded")
    this.write(hoverOn)
  }

  // Storage can be blocked (private window): the choice holds for this page only
  read() {
    try {
      return localStorage.getItem(STORAGE_KEY)
    } catch {
      return null
    }
  }

  write(hoverOn) {
    try {
      if (hoverOn) {
        localStorage.setItem(STORAGE_KEY, ON)
        localStorage.removeItem("side_nav")
      } else {
        localStorage.removeItem(STORAGE_KEY)
      }
    } catch {
      // Nothing to do: the next page starts with the button
    }
  }
}
