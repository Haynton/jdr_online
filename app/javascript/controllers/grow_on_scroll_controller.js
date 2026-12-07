import { Controller } from "@hotwired/stimulus"

// A frame that grows to the whole screen while its section scrolls by (the tablet of the home page): the section
// gives --grow, from 0 when it reaches the top of the screen to 1 a little before its end, and the classes of the frame
// read it. Kept at 0 on a phone (no room to grow) and for a device that asks for less motion. Once grown to the share
// the page asks (grownAt, its full size by default; from the start where it does not grow), the section takes
// data-grown and tells it: grow-on-scroll:grown
const SHARE_OF_THE_WAY = 0.7
const WIDE_ENOUGH = "(min-width: 768px) and (prefers-reduced-motion: no-preference)"

export default class extends Controller {
  static values = { grownAt: { type: Number, default: 1 } }

  connect() {
    this.wideEnough = matchMedia(WIDE_ENOUGH)
    this.scheduleGrowth = () => this.scheduleFrame()
    addEventListener("scroll", this.scheduleGrowth, { passive: true })
    addEventListener("resize", this.scheduleGrowth)
    this.grow()
  }

  disconnect() {
    removeEventListener("scroll", this.scheduleGrowth)
    removeEventListener("resize", this.scheduleGrowth)
  }

  scheduleFrame() {
    if (this.frameAsked) return

    this.frameAsked = true
    requestAnimationFrame(() => {
      this.frameAsked = false
      this.grow()
    })
  }

  grow() {
    this.element.style.setProperty("--grow", this.wideEnough.matches ? this.progress() : 0)
    this.tellWhenGrown()
  }

  tellWhenGrown() {
    const grown = !this.wideEnough.matches || this.progress() >= this.grownAtValue
    if (grown === this.element.hasAttribute("data-grown")) return

    this.element.toggleAttribute("data-grown", grown)
    if (grown) this.dispatch("grown")
  }

  progress() {
    const section = this.element.getBoundingClientRect()
    const way = (section.height - innerHeight) * SHARE_OF_THE_WAY
    if (way <= 0) return 0

    return Math.min(Math.max(-section.top / way, 0), 1)
  }
}
