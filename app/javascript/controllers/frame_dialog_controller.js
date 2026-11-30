import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// A window around a Turbo Frame (sheet_templates/fields/_dialog): a native <dialog>, opened once a page has loaded
// into the frame. Escape (native), a close button or a click beside it close it; closed, the frame is emptied, so that
// the next link loads its page again (a frame does not reload an address it already shows). A form saved in it closes
// it: the server then refreshes the page behind.
// refreshAfterSave: a window whose forms save without closing it (the settings of a table, game_tables/table_settings)
// loads the page behind again, so that the page shows the change: at once on a page that refreshes by morphing (« Mes
// tables »: an invitation declined from the bell left its card, Anthony's report), the open window left as it is;
// otherwise once closed, if something was saved (a whole new page would close the window)
export default class extends Controller {
  static targets = ["frame"]
  static values = { refreshAfterSave: Boolean }

  // showModal focuses the first button, the close cross: the window takes the focus itself instead
  open() {
    if (this.element.open) return

    this.element.showModal()
    this.element.focus()
  }

  close() {
    if (this.element.open) this.element.close()
  }

  // A click on the backdrop reaches the <dialog> itself; a click inside lands on its content
  closeOnBackdrop(event) {
    if (event.target === this.element) this.close()
  }

  // A refused form stays in the window, with its errors
  closeOnSuccess(event) {
    if (event.detail.success && !event.target.dataset.keepsDialogOpen) this.close()
  }

  // A form that leaves the window for a whole page (data-turbo-frame="_top": accepting an invitation, deleting a table)
  // is not noted: the page it opens is already new, refreshing the old one would get in its way
  noteSaved(event) {
    if (!event.detail.success || event.target.dataset.turboFrame === "_top") return

    this.savedSomething = true
    if (this.refreshAfterSaveValue && pageRefreshesByMorphing()) this.refreshPageBehind()
  }

  refreshPageBehind() {
    this.savedSomething = false
    Turbo.session.refresh(window.location.href)
  }

  // A morphing puts every element back as the server writes it, this window closed and empty included: left as it is
  // while it is open
  keepWhileOpen(event) {
    if (event.target === this.element && this.element.open) event.preventDefault()
  }

  empty() {
    this.frameTarget.removeAttribute("src")
    this.frameTarget.replaceChildren()
    if (!this.refreshAfterSaveValue || !this.savedSomething) return

    this.savedSomething = false
    Turbo.visit(window.location.href, { action: "replace" })
  }
}

function pageRefreshesByMorphing() {
  return document.querySelector("meta[name='turbo-refresh-method']")?.content === "morph"
}
