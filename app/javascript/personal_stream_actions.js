import { Turbo } from "@hotwired/turbo-rails"

// The turbo stream actions of the personal stream of a user (PersonalStream): what changed for them elsewhere

const myTablesPath = (stream) => stream.getAttribute("fallback-path")
const onPagesOf = (tablePath) => window.location.pathname === tablePath ||
  window.location.pathname.startsWith(`${tablePath}/`)
const refreshesByMorphing = () => document.querySelector("meta[name='turbo-refresh-method']")?.content === "morph"

// A frame loaded again from the server (the bell): its old content stays until the new one arrives
Turbo.StreamActions.load_frame = function () {
  const source = this.getAttribute("src")
  this.targetElements.forEach((frame) => {
    if (frame.getAttribute("src") === source) frame.reload()
    else frame.setAttribute("src", source)
  })
}

// Removed from the table, or the table deleted: a page of it is left for "My tables", which refreshes
Turbo.StreamActions.table_left = function () {
  if (onPagesOf(this.getAttribute("table-path"))) return Turbo.visit(myTablesPath(this), { action: "replace" })
  if (window.location.pathname === myTablesPath(this)) Turbo.session.refresh(window.location.href)
}

// Someone joined, left or answered an invitation: "My tables" and the pages of the table that refresh by morphing
// (an open window left as it is), and the section Players of the settings of the table in its window
Turbo.StreamActions.table_changed = function () {
  const tablePath = this.getAttribute("table-path")
  const playersPath = `${tablePath}/table_settings/players`
  const followed = window.location.pathname === myTablesPath(this) || onPagesOf(tablePath)
  // The section Players opened as a page: nothing typed to lose there
  if ((followed && refreshesByMorphing()) || window.location.pathname === playersPath) {
    Turbo.session.refresh(window.location.href)
  }

  document.querySelectorAll(`turbo-frame[src*='${playersPath}']`).forEach((frame) => frame.reload())
}

// A page that changed (the friends, in the settings): reloaded where it is open, as a page or in the window of the
// settings
Turbo.StreamActions.page_changed = function () {
  const path = this.getAttribute("path")
  if (window.location.pathname === path) return Turbo.session.refresh(window.location.href)

  document.querySelectorAll("turbo-frame[src]").forEach((frame) => {
    if (new URL(frame.src, window.location.href).pathname === path) frame.reload()
  })
}
