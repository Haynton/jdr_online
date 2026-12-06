import { Controller } from "@hotwired/stimulus"

// The window of the fighters (game_rooms/_fighters_window), opened by « +N » of the strip. The strip is sent again by
// the server at each change (an order saved from this very window): the window, part of it, opens again by itself
// when it was open, remembered in this tab (sessionStorage) for this room
export default class extends Controller {
  static targets = ["dialog", "row"]

  connect() {
    if (readStored(this.storageKey) === "open") this.open()
  }

  open() {
    if (!this.hasDialogTarget || this.dialogTarget.open) return

    this.dialogTarget.showModal()
    this.dialogTarget.focus()
    writeStored(this.storageKey, "open")
    // The arrows were worked out while the window was closed (no width): again, now that it shows
    this.rowTarget.dispatchEvent(new Event("scroll"))
  }

  close() {
    this.dialogTarget.close()
  }

  closeOnBackdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }

  // Closed by its cross, Escape, a click beside it or a quick sheet opened: it no longer opens again by itself. Not
  // when the strip is sent again: the window then leaves the page open, without a close event
  forget() {
    writeStored(this.storageKey, null)
  }

  get storageKey() {
    return `game_room_fighters_window:${window.location.pathname}`
  }
}

const readStored = (storageKey) => {
  try {
    return sessionStorage.getItem(storageKey)
  } catch {
    return null
  }
}

const writeStored = (storageKey, value) => {
  try {
    if (value) {
      sessionStorage.setItem(storageKey, value)
    } else {
      sessionStorage.removeItem(storageKey)
    }
  } catch {
    // Storage blocked (private window): the window does not open again after the strip is sent again
  }
}
