import { Controller } from "@hotwired/stimulus"
import { reloadReceivers } from "hand_over_receivers"

// Opens a native window from a button (« Donner de l'argent » in the panel « Objets »): the window takes the focus
// itself, Escape (native), a close button or a click beside it close it, and the focus goes back to the button. The
// buttons are rendered hidden and shown here: without JavaScript, no window opens.
// However the window closes (Escape and a form sent close it natively, and the browser gives the focus back to the
// button with its ring: Anthony's report on « Défenses », 6 December), the ring shows only after a key
export default class extends Controller {
  static targets = ["opener", "dialog"]

  connect() {
    this.openerTargets.forEach((opener) => { opener.hidden = false })
  }

  dialogTargetConnected(dialog) {
    dialog.addEventListener("keydown", this.noteKeyboard)
    dialog.addEventListener("close", this.returnFocus)
  }

  dialogTargetDisconnected(dialog) {
    dialog.removeEventListener("keydown", this.noteKeyboard)
    dialog.removeEventListener("close", this.returnFocus)
  }

  open(event) {
    this.opener = event.currentTarget
    this.closedWithKeyboard = false
    reloadReceivers(this.dialogTarget)
    this.dialogTarget.showModal()
    this.dialogTarget.focus()
  }

  close() {
    this.dialogTarget.close()
  }

  closeAfterSending(event) {
    if (event.detail.success) this.close()
  }

  // A click on the backdrop reaches the <dialog> itself; a click inside lands on its content
  closeOnBackdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }

  noteKeyboard = (event) => {
    if (["Escape", "Enter", " "].includes(event.key)) this.closedWithKeyboard = true
  }

  // The browser has given the focus back already, ring included: taken away first, else focus() does nothing
  returnFocus = () => {
    if (!this.opener?.isConnected) return

    this.opener.blur()
    this.opener.focus({ focusVisible: Boolean(this.closedWithKeyboard) })
  }
}
