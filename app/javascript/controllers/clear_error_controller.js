import { Controller } from "@hotwired/stimulus"

// The error the server wrote over a block (an item of your choice still to pick, a magic item still to choose) goes
// away as soon as what it asks is done, without waiting for Continue (decision of 28 November). On each change, the
// lists to fill (pick targets) that the page shows: a list filled loses its aria-invalid (its label stops being red),
// and once none is empty, the messages are hidden and the block is no longer invalid. A list of an option not shown
// (a panel hidden by CSS) does not count. Once nothing in the page is invalid any more, the floating errors of the step
// that stay (toasts of duration 0) close too. The server checks again on Continue
export default class extends Controller {
  static targets = ["message", "pick"]

  check() {
    const shownPicks = this.pickTargets.filter((pick) => pick.offsetParent !== null)
    shownPicks.filter((pick) => pick.value).forEach((pick) => pick.removeAttribute("aria-invalid"))
    if (shownPicks.some((pick) => !pick.value)) return

    this.messageTargets.forEach((message) => { message.hidden = true })
    this.element.removeAttribute("aria-invalid")
    this.closeStepError()
  }

  closeStepError() {
    if (document.querySelector("main [aria-invalid=true]")) return

    document.querySelectorAll("[data-controller~=toast][data-toast-duration-value='0'] [data-toast-target=closeButton]")
      .forEach((button) => button.click())
  }
}
