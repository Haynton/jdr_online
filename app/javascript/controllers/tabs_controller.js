import { Controller } from "@hotwired/stimulus"

// Tabs: a row of tab buttons, one panel shown at a time (the pattern of tabs of the WAI-ARIA guide: arrows and
// Home / End move between the tabs, the chosen tab alone is in the tab order). The tab list is rendered hidden and
// shown here: without JavaScript, every panel shows one under the other, under its own heading. A refresh by morphing
// puts the page back as the server drew it: the choice is shown again. selectedIndex: the tab shown first (a form
// refused in another tab than the first one shows its errors). keepTallest: every panel takes the height of the
// tallest one, measured when the page opens and when the window is resized (the feats of the levels, decision of
// 29 November): the step is centred on it once, and opening another tab moves nothing
export default class extends Controller {
  static targets = ["list", "tab", "panel"]
  static values = { selectedIndex: Number, keepTallest: Boolean }

  connect() {
    this.selectedIndex = this.selectedIndexValue
    this.show()
    if (!this.keepTallestValue) return

    this.keepTallestHeight = this.keepTallestHeight.bind(this)
    this.keepTallestHeight()
    window.addEventListener("resize", this.keepTallestHeight)
  }

  disconnect() {
    if (this.keepTallestValue) window.removeEventListener("resize", this.keepTallestHeight)
  }

  // After a refresh by morphing (turbo:morph), which puts back the page as the server drew it
  refresh() {
    this.show()
  }

  // The tabs sent again by morphing (game_rooms/sheet_again) come back as the server drew them, the first tab shown
  keepTheTabShown(event) {
    if (event.target === this.element) this.show()
  }

  choose(event) {
    this.selectedIndex = this.tabTargets.indexOf(event.currentTarget)
    this.show()
  }

  moveWithKeys(event) {
    const lastIndex = this.tabTargets.length - 1
    // Up and down too, for a list of tabs one under the other (aria-orientation="vertical": the window of the
    // settings of the game room)
    const nextIndexByKey = { ArrowRight: this.selectedIndex + 1, ArrowLeft: this.selectedIndex - 1,
                             ArrowDown: this.selectedIndex + 1, ArrowUp: this.selectedIndex - 1, Home: 0,
                             End: lastIndex }
    if (!(event.key in nextIndexByKey)) return

    event.preventDefault()
    this.selectedIndex = (nextIndexByKey[event.key] + lastIndex + 1) % (lastIndex + 1)
    this.show()
    this.tabTargets[this.selectedIndex].focus()
  }

  // Each panel shown in turn for its height, before the page is painted again: nothing shows
  keepTallestHeight() {
    this.panelTargets.forEach((panel) => { panel.style.minHeight = "" })
    const heights = this.panelTargets.map((panel) => {
      const wasHidden = panel.hidden
      panel.hidden = false
      const height = panel.offsetHeight
      panel.hidden = wasHidden
      return height
    })
    const tallest = Math.max(...heights)
    this.panelTargets.forEach((panel) => { panel.style.minHeight = `${tallest}px` })
  }

  show() {
    // Written in the element: a window kept open across a refresh of the page (data-turbo-permanent, the window of a
    // character in the game room) connects again on the tab chosen
    this.selectedIndexValue = this.selectedIndex
    this.listTarget.hidden = false
    this.tabTargets.forEach((tab, index) => {
      const isSelected = index === this.selectedIndex
      tab.setAttribute("aria-selected", isSelected)
      tab.tabIndex = isSelected ? 0 : -1
    })
    this.panelTargets.forEach((panel, index) => {
      panel.hidden = index !== this.selectedIndex
      // A panel hidden by CSS from the first paint (scripted:hidden: none flashes before this controller runs)
      panel.classList.remove("scripted:hidden")
    })
  }
}
