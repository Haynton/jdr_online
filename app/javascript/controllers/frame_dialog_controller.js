import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { pageRefreshesByMorphing } from "page_refresh"

// A window around a Turbo Frame (sheet_templates/fields/_dialog): a native <dialog>, opened once a page has loaded
// into the frame. Escape (native), a close button or a click beside it close it; closed, the frame is emptied, so that
// the next link loads its page again (a frame does not reload an address it already shows). A form saved in it closes
// it: the server then refreshes the page behind.
// refreshAfterSave: a window whose forms save without closing it (the settings of a table, game_tables/table_settings)
// loads the page behind again, so that the page shows the change: at once on a page that refreshes by morphing (« Mes
// tables »: an invitation declined from the bell left its card, Anthony's report), the open window left as it is;
// otherwise once closed, if something was saved (a whole new page would close the window)
// modal: false, anchor: a window that leaves the page behind it in use (« Attaquer » of the game room, decision of
// Anthony, 4 December: its targets are chosen on the board too, as in the mock-up turn-actions.html), shown without
// a backdrop just above the element of the anchor, 12 px from it, centred on it; Escape closes it (closeWithEscape:
// only a modal window closes by itself), a click beside it does not.
// side: "left", a small window of the turn (TurnWindowsHelper) on the left of its anchor, its foot level with the foot
// of the anchor, never under the cameras (TOP_RESERVE); above it when there is no room on its left; where its title
// moved it (window_drag_controller.js), there again. On a phone, above the anchor, the whole width
// openWhile: a window of a player's turn (« Attaquer », « Actions », « Objets »), closed once nothing on the page
// matches it any more: the turn over, its card is no longer « playing »
const ANCHOR_GAP = 12
const SCREEN_MARGIN = 16
const TOP_RESERVE = 88
const PHONE_MARGIN = 12
const WIDE_SCREEN = "(min-width: 768px)"

export default class extends Controller {
  static targets = ["frame"]
  static values = {
    refreshAfterSave: Boolean, modal: { type: Boolean, default: true }, anchor: String, side: String, openWhile: String
  }

  // A window kept open across a refresh that replaces the page (data-turbo-permanent: the game room) is put back into
  // the new page, out of the top layer: open, but no longer a window over the page. It opens as one again (the
  // attribute removed, not close(), which would empty its frame)
  connect() {
    this.watchTheSize()
    if (!this.modalValue || !this.element.open || this.element.matches(":modal")) return

    this.element.removeAttribute("open")
    this.element.showModal()
  }

  disconnect() {
    this.sizeWatcher?.disconnect()
    this.turnWatcher?.disconnect()
  }

  // A window beside the card grows as it is used (a target chosen, « Bonus… » unfolded): placed again, its foot stays
  // at the foot of the card instead of going below it
  watchTheSize() {
    if (this.modalValue || this.sideValue !== "left") return

    this.sizeWatcher = new ResizeObserver(() => this.place())
    this.sizeWatcher.observe(this.element)
  }

  // showModal focuses the first button, the close cross: the window takes the focus itself instead
  open() {
    if (this.element.open) return

    this.modalValue ? this.element.showModal() : this.element.show()
    this.place()
    this.element.focus()
    this.watchTheTurn()
  }

  // The card is morphed (its attribute changes) or replaced (a resync): both are seen while the window is open
  watchTheTurn() {
    if (!this.openWhileValue) return

    this.turnWatcher ??= new MutationObserver(() => this.closeOutOfItsTurn())
    this.turnWatcher.observe(document.body, { subtree: true, childList: true, attributes: true,
                                              attributeFilter: ["data-player-turn-card"] })
  }

  closeOutOfItsTurn() {
    if (!document.querySelector(this.openWhileValue)) this.close()
  }

  // Above its anchor, as wide as it allows, no higher than the screen above the anchor; without it (the card of a
  // creature closed: an attack of opportunity), in the middle of the screen
  place() {
    if (this.modalValue || !this.element.open) return

    const anchor = this.anchorValue && document.querySelector(this.anchorValue)
    if (!this.shown(anchor)) return this.placeInTheMiddle()

    const box = anchor.getBoundingClientRect()
    if (this.sideValue === "left" || this.element.dataset.movedTo) return this.placeBeside(box)

    const width = this.element.offsetWidth
    // On a phone it is as wide as the screen but 8 px each side, like the card below it
    const margin = Math.min(SCREEN_MARGIN, (window.innerWidth - width) / 2)
    const left = Math.min(Math.max(box.left + box.width / 2 - width / 2, margin), window.innerWidth - width - margin)
    Object.assign(this.element.style, {
      left: `${left}px`,
      bottom: `${window.innerHeight - box.top + ANCHOR_GAP}px`,
      maxHeight: `${box.top - ANCHOR_GAP - SCREEN_MARGIN}px`
    })
  }

  shown(anchor) {
    return Boolean(anchor) && (anchor.tagName !== "DIALOG" || anchor.open) && anchor.getClientRects().length > 0
  }

  placeInTheMiddle() {
    if (this.element.dataset.movedTo) return this.placeBeside(this.element.getBoundingClientRect())

    this.element.style.maxHeight = `${window.innerHeight - TOP_RESERVE - SCREEN_MARGIN}px`
    Object.assign(this.element.style, {
      left: `${Math.max((window.innerWidth - this.element.offsetWidth) / 2, 0)}px`,
      top: `${Math.max((window.innerHeight - this.element.offsetHeight) / 2, TOP_RESERVE)}px`,
      bottom: "auto"
    })
  }

  placeBeside(box) {
    if (!window.matchMedia(WIDE_SCREEN).matches) return this.placeAboveOnAPhone(box)

    const moved = this.element.dataset.movedTo?.split(",").map(Number)
    if (!moved && box.left - this.element.offsetWidth - ANCHOR_GAP < SCREEN_MARGIN) return this.placeAboveIt(box)

    this.element.style.maxHeight = `${window.innerHeight - TOP_RESERVE - SCREEN_MARGIN}px`
    const height = this.element.offsetHeight
    const [left, top] = moved ?? [box.left - this.element.offsetWidth - ANCHOR_GAP, box.bottom - height]
    Object.assign(this.element.style, {
      left: `${Math.min(Math.max(left, SCREEN_MARGIN), window.innerWidth - this.element.offsetWidth - SCREEN_MARGIN)}px`,
      top: `${Math.min(Math.max(top, TOP_RESERVE), window.innerHeight - height - SCREEN_MARGIN)}px`,
      bottom: "auto"
    })
  }

  // No room on its left (a screen of 800 px): above its anchor, growing upwards, on the side of it that hides the
  // fewest of the creatures lit on the board and of the attacker (aim_marks.js)
  placeAboveIt(box) {
    const width = this.element.offsetWidth
    const bottom = box.top - ANCHOR_GAP
    const top = Math.max(bottom - this.element.offsetHeight, TOP_RESERVE)
    const lefts = [box.right - width, box.left, SCREEN_MARGIN]
      .map((left) => Math.min(Math.max(left, SCREEN_MARGIN), window.innerWidth - width - SCREEN_MARGIN))
    const hidden = (left) => this.boardMarks().filter((mark) => mark.right > left && mark.left < left + width &&
                                                             mark.bottom > top && mark.top < bottom).length
    const left = lefts.reduce((best, candidate) => (hidden(candidate) < hidden(best) ? candidate : best))
    Object.assign(this.element.style, {
      left: `${left}px`,
      top: "auto",
      bottom: `${window.innerHeight - bottom}px`,
      maxHeight: `${bottom - TOP_RESERVE}px`
    })
  }

  boardMarks() {
    const marks = document.querySelector("[data-aim-marks]")
    if (!marks) return []

    const attacker = document.querySelector(`[data-board-token-id="${marks.dataset.attacker}"]`)
    return [...marks.querySelectorAll("circle"), attacker].filter(Boolean).map((mark) => mark.getBoundingClientRect())
  }

  placeAboveOnAPhone(box) {
    Object.assign(this.element.style, {
      left: `${PHONE_MARGIN}px`,
      top: "auto",
      bottom: `${window.innerHeight - box.top + PHONE_MARGIN}px`,
      maxHeight: `${box.top - 2 * PHONE_MARGIN}px`
    })
  }

  closeWithEscape(event) {
    if (this.modalValue || !this.element.open) return

    event.preventDefault()
    this.close()
  }

  close() {
    if (this.element.open) this.element.close()
  }

  // A click on the backdrop reaches the <dialog> itself; a click inside lands on its content
  closeOnBackdrop(event) {
    if (event.target === this.element) this.close()
  }

  // A window the server ends (an attack of a creature missed or its damage rolled, attack_rolls/_next_step): its frame
  // comes back marked
  frameTargetConnected(frame) {
    if (frame.hasAttribute("data-closes-dialog")) this.close()
  }

  // A refused form stays in the window, with its errors. A form marked to keep it open, or in a part marked so (the
  // tab « En jeu » of a creature: its hit points between − and +, game_tables/npcs/_window_tabs), or sent by a button
  // marked so (« Ajouter » a weapon of the game in the form of a creature), leaves it open
  closeOnSuccess(event) {
    const submitter = event.detail.formSubmission?.submitter
    const keptOpen = event.target.closest("[data-keeps-dialog-open]") || submitter?.closest("[data-keeps-dialog-open]")
    if (event.detail.success && !keptOpen) this.close()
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

  rememberOpen() {
    this.openBeforeRender = this.element.open
  }

  // A morphing may move the window among the elements of the page. Chrome moves it as it is (moveBefore); a browser
  // without moveBefore (Safari) takes it out and puts it back, and a <dialog> taken out of the page loses its place
  // above it: still open, it lay in the flow at the bottom of the page, out of sight, as if closed (Anthony's report of
  // 30 November, choosing a cover in the settings of a table). Open before the render, it is shown as a window again,
  // its content kept
  keepAsWindow() {
    const wasOpen = this.openBeforeRender
    this.openBeforeRender = false
    if (!wasOpen || !this.element.isConnected || this.element.matches(":modal")) return

    if (this.element.open) this.element.close()
    this.open()
  }

  // A close event that arrives once the window is open again (keepAsWindow) changes nothing
  empty() {
    if (this.element.open) return

    this.turnWatcher?.disconnect()
    this.frameTarget.removeAttribute("src")
    this.frameTarget.replaceChildren()
    if (!this.refreshAfterSaveValue || !this.savedSomething) return

    this.savedSomething = false
    Turbo.visit(window.location.href, { action: "replace" })
  }
}
