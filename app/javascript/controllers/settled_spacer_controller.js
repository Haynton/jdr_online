import { Controller } from "@hotwired/stimulus"

// The spacer above a step that grows while the player chooses (the feat of the species, the spells): it centers the
// step when the page opens, then keeps that height, so what opens afterwards grows downward, into the room above the
// buttons, and nothing moves under the pointer (decision of 29 November). Measured again when the window is resized
export default class extends Controller {
  connect() {
    this.settle = this.settle.bind(this)
    requestAnimationFrame(this.settle)
    window.addEventListener("resize", this.settle)
  }

  disconnect() {
    window.removeEventListener("resize", this.settle)
  }

  settle() {
    this.element.style.flex = ""
    const centeredHeight = this.element.offsetHeight
    this.element.style.flex = `0 0 ${centeredHeight}px`
  }
}
