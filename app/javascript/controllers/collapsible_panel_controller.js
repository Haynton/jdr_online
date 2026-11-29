import { Controller } from "@hotwired/stimulus"

// A panel that folds to its head and opens again (the panel of the map editor, decision of 29 November, like the
// panels of Figma): data-collapsed on the panel, aria-expanded on its button. Always unfolded when the page opens
// (Anthony's request: the choice is no longer kept from a visit to the next); folded, it stays so while the page is
// refreshed by morphing (a map renamed), which puts the panel back as the server drew it. Each change is announced
// (collapsible-panel:toggled), so that what lies under the panel follows (the map editor frames the map again)
export default class extends Controller {
  static targets = ["button"]

  connect() {
    this.show(false)
  }

  // Opened by another control of the panel (a tab chosen while it is folded)
  open() {
    if (this.collapsed) this.show(false)
  }

  toggle() {
    this.show(!this.collapsed)
  }

  // After a refresh by morphing (turbo:morph), which does not connect the controller again
  restore() {
    this.show(this.collapsed)
  }

  show(collapsed) {
    this.collapsed = collapsed
    this.element.toggleAttribute("data-collapsed", collapsed)
    this.buttonTarget.setAttribute("aria-expanded", String(!collapsed))
    this.dispatch("toggled", { detail: { collapsed } })
  }
}
