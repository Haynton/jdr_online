import { Controller } from "@hotwired/stimulus"

// The window of the death saving throws of a player's own character (game_rooms/vitals/_death_saves_window). Its
// content, replaced by the streams when the hit points change, says whether it is shown (data-shown, at 0 hit points):
// the window opens then, unless its player reduced it in this tab (sessionStorage, by the id of the character), and
// closes otherwise; back above 0, the reduced window is forgotten, so that a next fall opens it again. A roll opens it
// again too: the card of the roll is put in its stage, which this watches
const STORAGE_PREFIX = "death_saves_reduced_"

export default class extends Controller {
  static targets = ["dialog", "content", "stage"]
  static values = { character: String }

  stageTargetConnected(stage) {
    this.stageWatcher = new MutationObserver(() => {
      if (stage.childElementCount > 0) this.open()
    })
    this.stageWatcher.observe(stage, { childList: true })
  }

  stageTargetDisconnected() {
    this.stageWatcher?.disconnect()
  }

  // Each content the streams bring, and the first one
  contentTargetConnected(content) {
    if (content.dataset.shown !== "true") {
      this.forgetReduced()
      if (this.dialogTarget.open) this.dialogTarget.close()
      return
    }

    if (!this.wasReduced()) this.open()
  }

  reduce() {
    this.rememberReduced()
    this.dialogTarget.close()
  }

  open() {
    if (this.dialogTarget.open) return

    this.dialogTarget.showModal()
    // showModal focuses the first button, « Réduire »: the window takes the focus itself instead
    this.dialogTarget.focus()
  }

  get storageKey() {
    return `${STORAGE_PREFIX}${this.characterValue}`
  }

  wasReduced() {
    try {
      return sessionStorage.getItem(this.storageKey) === "1"
    } catch {
      return false
    }
  }

  rememberReduced() {
    try {
      sessionStorage.setItem(this.storageKey, "1")
    } catch {
      // Storage refused (a private window): the window simply opens again with the next change
    }
  }

  forgetReduced() {
    try {
      sessionStorage.removeItem(this.storageKey)
    } catch {
      // Nothing was stored
    }
  }
}
