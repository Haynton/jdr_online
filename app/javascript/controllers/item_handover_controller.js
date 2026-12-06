import { Controller } from "@hotwired/stimulus"

// « Donner » on a line of an inventory (the player's panel « Inventaire », the sheet a game master opened): opens the
// window that hands the item to another player (game_rooms/_item_handover_dialog) for that item: its name in the
// title, the address of its line in the form, how many from 1 up to all it has (hidden when it has one). The window
// takes the focus itself and gives it back to the button. The buttons are rendered hidden and shown here: without
// JavaScript, no window opens
export default class extends Controller {
  static targets = ["opener", "dialog", "title", "form", "quantity", "count"]
  static values = { title: String }

  connect() {
    this.openerTargets.forEach((opener) => { opener.hidden = false })
  }

  // Escape closes the window natively, and the browser gives the focus back with its ring: taken again without it
  dialogTargetConnected(dialog) {
    dialog.addEventListener("close", this.returnFocus)
  }

  dialogTargetDisconnected(dialog) {
    dialog.removeEventListener("close", this.returnFocus)
  }

  open(event) {
    const { url, name, count } = event.params
    this.opener = event.currentTarget
    this.formTarget.action = url
    this.titleTarget.textContent = this.titleValue.replace("__ITEM__", name)
    this.countTarget.max = count
    this.countTarget.value = 1
    this.quantityTarget.hidden = count <= 1
    this.dialogTarget.showModal()
    this.dialogTarget.focus()
  }

  close() {
    this.dialogTarget.close()
  }

  returnFocus = () => {
    if (!this.opener?.isConnected) return

    this.opener.blur()
    this.opener.focus({ focusVisible: false })
  }

  // A click on the backdrop reaches the <dialog> itself; a click inside lands on its content
  closeOnBackdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }
}
