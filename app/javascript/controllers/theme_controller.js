import { Controller } from "@hotwired/stimulus"

// Must stay in sync with theme_preload.js: same storage key, same values
const themeStorageKey = "theme"
const systemDarkQuery = "(prefers-color-scheme: dark)"
// Several theme controls could share a page: each one tells the others, and applies the choice itself
const themeChangedEvent = "theme:changed"

export default class extends Controller {
  // choiceButton: the choices (light, dark, and system unless day_and_night) of shared/_theme_selector
  static targets = ["choiceButton"]

  connect() {
    this.systemDarkMedia = window.matchMedia(systemDarkQuery)
    this.followThemeChange = () => this.applyTheme()
    this.systemDarkMedia.addEventListener("change", this.followThemeChange)
    window.addEventListener(themeChangedEvent, this.followThemeChange)
    this.applyTheme()
  }

  disconnect() {
    this.systemDarkMedia.removeEventListener("change", this.followThemeChange)
    window.removeEventListener(themeChangedEvent, this.followThemeChange)
  }

  choose({ params: { choice } }) {
    this.saveChoice(choice)
    this.announceThemeChange()
  }

  // Every theme control of the page, this one included, applies the new choice
  announceThemeChange() {
    window.dispatchEvent(new CustomEvent(themeChangedEvent))
  }

  applyTheme() {
    const savedChoice = this.readSavedChoice()
    const isDark = this.isDark(savedChoice)
    document.documentElement.classList.toggle("dark", isDark)
    const shownChoice = this.offersSystem() ? savedChoice : (isDark ? "dark" : "light")
    this.choiceButtonTargets.forEach((choiceButton) => {
      const isSelected = choiceButton.dataset.themeChoiceParam === shownChoice
      choiceButton.setAttribute("aria-pressed", String(isSelected))
    })
  }

  // Without « Système » (day and night only, the bar of the visitors), the theme the device shows is the one pressed
  offersSystem() {
    return this.choiceButtonTargets.some((choiceButton) => choiceButton.dataset.themeChoiceParam === "system")
  }

  isDark(choice) {
    if (choice === "system") return this.systemDarkMedia.matches
    return choice === "dark"
  }

  // "system" is stored as no value at all, exactly what theme_preload.js reads as "follow the device"
  saveChoice(choice) {
    try {
      if (choice === "system") {
        localStorage.removeItem(themeStorageKey)
      } else {
        localStorage.setItem(themeStorageKey, choice)
      }
    } catch {
      // Storage blocked: the choice still applies to this page, it just is not remembered
    }
  }

  readSavedChoice() {
    try {
      const storedChoice = localStorage.getItem(themeStorageKey)
      return ["light", "dark"].includes(storedChoice) ? storedChoice : "system"
    } catch {
      return "system"
    }
  }
}
