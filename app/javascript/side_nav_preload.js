// Runs in the <head>, before the page is painted, like theme_preload.js: setting the class from a Stimulus
// controller would first show the folded side navigation, then make it jump open.
// Must stay in sync with controllers/side_nav_controller.js: same storage key, same value.
// The unfolding on hover (Paramètres › Affichage) too: same key and value as controllers/side_nav_hover_controller.js;
// it wins over the saved unfolding, the navigation then stays folded until it is hovered
(() => {
  const sideNavStorageKey = "side_nav"
  const expandedValue = "expanded"
  const hoverStorageKey = "side_nav_hover"
  const hoverValue = "on"

  // Storage can be blocked (private browsing, strict privacy settings): the navigation then stays folded
  const readSaved = (key) => {
    try {
      return localStorage.getItem(key)
    } catch {
      return null
    }
  }

  const unfoldsOnHover = readSaved(hoverStorageKey) === hoverValue
  document.documentElement.classList.toggle("nav-hover", unfoldsOnHover)
  document.documentElement.classList.toggle("nav-expanded", !unfoldsOnHover && readSaved(sideNavStorageKey) === expandedValue)
})()
