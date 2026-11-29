import { Controller } from "@hotwired/stimulus"

// The search of the step "Spells and items" of a table (and of the tabs of the panel of the map editor): hides the
// entries whose name does not contain what is typed, without accents or capitals ("Détection" and "detection" find
// each other, as TableCatalogHelper#catalog_search_name on the server), then the groups left empty, and says so when nothing is left. The search is rendered hidden and
// shown here: without JavaScript, every entry stays shown. The page is refreshed by morphing once an entry or a switch
// is saved: the search, hidden again by the page from the server, is shown again and applied again (turbo:morph).
// The lists beside the search (filter targets, CatalogFiltersHelper) keep only the entries of the value chosen: each
// entry carries its values (data-filter-values), and an entry stays shown only if it matches the search and every
// list chosen
export default class extends Controller {
  static targets = ["tools", "search", "filter", "entry", "group", "noMatch"]

  connect() {
    this.showTools()
  }

  showTools() {
    if (!this.hasToolsTarget) return

    this.toolsTarget.hidden = false
    if (this.searchTarget.value || this.chosenFilters().length) this.filter()
  }

  filter() {
    const query = searchable(this.searchTarget.value)
    const chosenFilters = this.chosenFilters()
    this.entryTargets.forEach((entry) => {
      entry.hidden = !entry.dataset.searchName.includes(query) || !matchesFilters(entry, chosenFilters)
    })
    this.groupTargets.forEach((group) => {
      group.hidden = !group.querySelector("[data-catalog-search-target='entry']:not([hidden])")
      if (group.tagName === "DETAILS") unfoldWhileSearching(group, query)
    })
    this.noMatchTarget.hidden = this.groupTargets.some((group) => !group.hidden)
  }

  // [key, value] of each list a value is chosen in
  chosenFilters() {
    return this.filterTargets.filter((list) => list.value !== "").map((list) => [list.dataset.filterKey, list.value])
  }
}

// A section that folds (<details>, the panel of the map editor) opens while something is searched, so that what is
// found shows; sections of one name open one at a time, so the name is set aside until the search is emptied. Then
// each section is put back open or closed as it was before the search (the one being used stays open)
function unfoldWhileSearching(group, query) {
  if (!query) {
    if (!group.dataset.foldGroup) return

    group.open = group.dataset.openBefore === "true"
    group.setAttribute("name", group.dataset.foldGroup)
    delete group.dataset.foldGroup
    delete group.dataset.openBefore
    return
  }
  if (group.getAttribute("name")) {
    group.dataset.foldGroup = group.getAttribute("name")
    group.dataset.openBefore = String(group.open)
    group.removeAttribute("name")
  }
  if (!group.hidden) group.open = true
}

function matchesFilters(entry, chosenFilters) {
  if (!chosenFilters.length) return true

  const values = JSON.parse(entry.dataset.filterValues || "{}")
  return chosenFilters.every(([key, value]) => values[key] === value)
}

function searchable(text) {
  return text.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().trim()
}
