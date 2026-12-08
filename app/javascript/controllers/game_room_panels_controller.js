import { Controller } from "@hotwired/stimulus"

// The panels of the game room (layouts/game_room): each tool of the bar (game_rooms/_toolbar) opens its panel beside it,
// one at a time; its tool again, the cross of the panel or Escape close it, and the focus goes back to the tool. The
// tools are links to their panel (#game-room-panel-…): without JavaScript the panel shows by :target; here, they
// become buttons (role, aria-expanded) and the panel shows by data-open, without changing the address.
// The open panel is remembered for this tab (sessionStorage, one key per table): saved from the panel (the rules, the
// language), or refreshed by the server (a player who levels up, a gift), the room comes back with it open, scrolled
// where it was. Only a click outside it (on the map or anywhere else), its tool, its cross or Escape close it
// (Anthony's rule of 30 November)
//
// « Paramètres », in the small island at the top left (game_rooms/_top_bar), opens the window of the settings of the game
// (game_rooms/_settings_dialog), a native <dialog> (Escape, the cross or a click beside it close it). A section saved
// there brings back to the room on ?settings=…: the window opens again (settingsOpen), and the address loses that
// parameter once it is closed
//
// Escape in a quiet room (no panel, window, creature in hand, token dragged, menu on the board, map being drawn,
// field being typed in) asks to leave the game, in the confirmation window (decision of Anthony, 4 December).
// Declared first among the actions on Escape of the room (layouts/game_room): the others put back what they had open
// before it could see it
// The scroll of the open panel when the room is rendered again: read back by the new controller (a module keeps it)
let keptScroll = null
// What Escape puts back on the board first (room_board_controller.js, room_map_tools_controller.js): a token being
// dragged (its ghost, the bubble of its distance), the menu of a token or of an event; and the deck of spells of the
// card (spell_deck_controller.js); and the quick sheet of a fighter opened from its portrait
// (combat_strip_controller.js), never the one of the turn, always open during the turns; the choice of the creature
// that reacts (act_window_controller.js)
const BUSY_BOARD = [
  "[data-drag-ghost]", "[data-room-board-target=moveBubble]:not([hidden])",
  "[data-room-board-target=tokenMenu]:not([hidden])", "[data-room-map-tools-target=eventMenu]:not([hidden])",
  "[data-spell-deck-target=deck]:not([hidden])", "[data-combat-strip-target=sheet]:not([hidden]):not([data-turn-sheet])",
  "[data-act-window-target=hint]:not([hidden])"
].join(", ")

// The band of the screen an open panel keeps to from 768 px (Anthony, 5 December: « moins haut : ils couvrent une
// partie des caméras et de la carte en bas »): under what stands at the top of its column (the cameras, the zoom),
// above what stands at its foot (the portraits, the card of the turn), PANEL_GAP from each, centred in it; what does
// not fit scrolls. Only what crosses its column counts; the quick sheet and the windows are never in the way
const PANEL_GAP = 12
const PANEL_SCREEN_MARGIN = 88
const PANEL_SCREEN = "(min-width: 768px)"
const TOP_OF_COLUMN = "#game-room-video-places > li, #game-room-view-tools"
const FOOT_OF_COLUMN = "#game-room-combat-strip :is(section, li, button)"
const NEVER_IN_THE_WAY = "[data-combat-strip-target=sheet], dialog"

export default class extends Controller {
  static targets = ["opener", "panel", "settingsOpener", "settingsDialog", "toolbar", "leaveForm"]
  static values = { settingsOpen: Boolean }

  connect() {
    this.openerTargets.forEach((opener) => {
      opener.setAttribute("role", "button")
      opener.setAttribute("aria-expanded", "false")
    })
    const panelId = this.takeOverTargetedPanel() || this.rememberedPanelId()
    if (this.panelTargets.some((panel) => panel.id === panelId)) {
      this.open(panelId, { focus: false })
      this.restoreScroll(panelId)
    }
    if (!this.hasSettingsOpenerTarget) return

    this.settingsOpenerTargets.forEach((opener) => { opener.hidden = false })
    if (this.settingsOpenValue) this.openSettings()
  }

  // showModal focuses the first button, the cross: the window takes the focus itself instead
  openSettings() {
    if (this.settingsDialogTarget.open) return

    this.settingsDialogTarget.showModal()
    this.settingsDialogTarget.focus()
  }

  closeSettings() {
    if (this.settingsDialogTarget.open) this.settingsDialogTarget.close()
  }

  // A click on the backdrop reaches the <dialog> itself; a click inside lands on its content
  closeSettingsOnBackdrop(event) {
    if (event.target === this.settingsDialogTarget) this.closeSettings()
  }

  // Escape (the native cancel of the window): the focus goes back with its ring, the keyboard is in use
  settingsCancelled() {
    this.settingsClosedWithKeyboard = true
  }

  // The focus goes back to « Paramètres », its gold ring shown only after the keyboard (Escape): after a click on the
  // cross or beside the window, the ring looked like a selected button (Anthony's request)
  settingsClosed() {
    const address = new URL(window.location.href)
    if (address.searchParams.has("settings")) {
      address.searchParams.delete("settings")
      history.replaceState(history.state, "", address.pathname + address.search)
    }
    this.shownSettingsOpener()?.focus({ focusVisible: Boolean(this.settingsClosedWithKeyboard) })
    this.settingsClosedWithKeyboard = false
  }

  shownSettingsOpener() {
    return this.hasSettingsOpenerTarget ? this.settingsOpenerTarget : null
  }

  askToLeave(event) {
    if (event.defaultPrevented || !this.hasLeaveFormTarget || !this.roomIsQuiet(event)) return

    event.preventDefault()
    this.leaveFormTarget.requestSubmit()
  }

  roomIsQuiet(event) {
    // A window open: a <dialog>, or a window kept in the page as an element (the roll of a creature, role="dialog")
    if (this.openPanelId || document.querySelector("dialog[open], [role=dialog]")) return false
    if (event.target.closest?.("input, textarea, select, [contenteditable]")) return false
    if (this.element.matches("[data-placing], [data-editing-map]")) return false

    return !this.element.querySelector(BUSY_BOARD)
  }

  toggle(event) {
    event.preventDefault()
    this.retractToolbar()
    const panelId = event.currentTarget.dataset.panelId
    this.usedOpener = event.currentTarget
    if (this.openPanelId === panelId) {
      this.close(event)
    } else {
      this.open(panelId)
    }
  }

  // A square that opens the window « Ma fiche » on one of its tabs (the inventory, game_rooms/_sheet_tab_button)
  openSheetTab(event) {
    event.preventDefault()
    const { window: windowId, tab: tabId } = event.params
    if (this.openPanelId !== windowId) this.open(windowId)
    document.getElementById(`${tabId}-tab`)?.click()
  }

  // A tool chosen folds the bar back over the board (its names would cover the panel just opened), until the mouse
  // leaves the bar: hovering it again unfolds it
  retractToolbar() {
    if (this.hasToolbarTarget) this.toolbarTarget.setAttribute("data-retracted", "")
  }

  releaseToolbar() {
    if (this.hasToolbarTarget) this.toolbarTarget.removeAttribute("data-retracted")
  }

  disconnect() {
    this.placesObserver?.disconnect()
  }

  open(panelId, { focus = true } = {}) {
    this.openPanelId = panelId
    this.panelTargets.forEach((panel) => panel.toggleAttribute("data-open", panel.id === panelId))
    this.fitOpenPanel()
    this.followThePlaces()
    this.openerTargets.forEach((opener) => {
      opener.setAttribute("aria-expanded", String(opener.dataset.panelId === panelId))
    })
    this.remember(panelId)
    if (focus) this.panelTargets.find((panel) => panel.id === panelId)?.focus()
  }

  // A click outside the open panel closes it. The map decides for itself (closeFromBoard: not after a drag, not with a
  // creature in hand); a tool toggles its panel, a square its tab of « Ma fiche »; a window opened from the panel
  // (« Donner ») is still the panel
  closeOnOutsideClick(event) {
    if (!this.openPanelId || !event.target.isConnected) return
    const kept = "[data-game-room-panels-target=panel], [data-game-room-panels-target=opener], dialog, " +
      "[data-room-board-target=map], [data-game-room-panels-tab-param]"
    if (event.target.closest(kept)) return

    this.close()
  }

  // A panel shown as a window (« Ma fiche », game_rooms/_sheet_window) lies on a dark veil over the room: a click on
  // the veil, beside the window, closes it
  closeOnBackdrop(event) {
    if (event.target === event.currentTarget) this.close(event)
  }

  fitOpenPanel() {
    const panel = this.panelTargets.find((candidate) => candidate.id === this.openPanelId)
    if (panel) this.fitPanel(panel)
  }

  // A stream may draw the strip of the fighters again (a new turn, a card that grows): measured once it is in
  fitAfterStream() {
    if (this.openPanelId) setTimeout(() => this.fitOpenPanel())
  }

  // A window (« Ma fiche », data-window) stays in the middle of the screen
  fitPanel(panel) {
    const wideScreen = window.matchMedia(PANEL_SCREEN).matches
    if (panel.dataset.movedTo && wideScreen) return

    this.forgetWhereMoved(panel)
    panel.style.top = ""
    panel.style.maxHeight = ""
    if (panel.hasAttribute("data-window") || !wideScreen) return

    const column = panel.getBoundingClientRect()
    const top = Math.max(PANEL_SCREEN_MARGIN - PANEL_GAP, ...this.edgesInColumn(TOP_OF_COLUMN, column, "bottom"))
    const bottom = Math.min(window.innerHeight - PANEL_SCREEN_MARGIN + PANEL_GAP,
                            ...this.edgesInColumn(FOOT_OF_COLUMN, column, "top"))
    panel.style.top = `${(top + bottom) / 2}px`
    panel.style.maxHeight = `${bottom - top - 2 * PANEL_GAP}px`
  }

  // A panel moved by its title (window_drag_controller.js) back to its column, on a phone
  forgetWhereMoved(panel) {
    if (!panel.dataset.movedTo) return

    delete panel.dataset.movedTo
    Object.assign(panel.style, { left: "", bottom: "", translate: "" })
  }

  // The edge facing the panel of each element shown in its column: at the top of the screen for the top, at the
  // bottom for the foot
  edgesInColumn(selector, column, edge) {
    const atTheTop = edge === "bottom"
    return [...document.querySelectorAll(selector)]
      .filter((element) => !element.closest(NEVER_IN_THE_WAY))
      .map((element) => element.getBoundingClientRect())
      .filter((box) => box.width > 0 && box.left < column.right && box.right > column.left)
      .filter((box) => (atTheTop ? box.bottom < window.innerHeight / 2 : box.top > window.innerHeight / 2))
      .map((box) => box[edge])
  }

  // The places of the call grow and shrink (folded, unfolded): the panel follows. The list is permanent, and arrives
  // after the controller (see CLAUDE.md, data-turbo-permanent): watched once a panel opens
  followThePlaces() {
    const places = document.getElementById("game-room-video-places")
    if (!places || this.followedPlaces === places) return

    this.placesObserver?.disconnect()
    this.followedPlaces = places
    this.placesObserver = new ResizeObserver(() => this.fitOpenPanel())
    this.placesObserver.observe(places)
  }

  keepScroll() {
    const scroller = this.openPanelId && document.querySelector(`#${this.openPanelId} [data-panel-scroll]`)
    keptScroll = scroller ? { panelId: this.openPanelId, top: scroller.scrollTop } : null
  }

  // Once the other controllers of the room have shown what they render hidden (its height final): set at once, the
  // panel came back a few lines further
  restoreScroll(panelId) {
    if (keptScroll?.panelId !== panelId) return

    const { top } = keptScroll
    keptScroll = null
    const scroller = this.panelTargets.find((panel) => panel.id === panelId).querySelector("[data-panel-scroll]")
    setTimeout(() => { if (scroller) scroller.scrollTop = top })
  }

  // A plain click on the map, or a creature taken in hand to be placed (room_board_controller.js, decision of 29
  // November), closes the open panel: the map is free. The focus goes back to its tool, without its ring
  closeFromBoard() {
    this.close()
  }

  // Escape in a window (the settings, « Donner »...) belongs to the window (its native closing): the panel under it
  // stays open
  close(event) {
    if (!this.openPanelId || document.querySelector("dialog[open]")) return

    event?.preventDefault()
    // Back to what opened it: a panel may have two openers (« Ma fiche »: its tool, and the player's own portrait
    // in the strip of the fighters)
    const opener = this.usedOpener?.dataset.panelId === this.openPanelId && this.usedOpener.isConnected
      ? this.usedOpener
      : this.openerTargets.find((target) => target.dataset.panelId === this.openPanelId)
    this.openPanelId = null
    this.panelTargets.forEach((panel) => panel.removeAttribute("data-open"))
    this.openerTargets.forEach((target) => target.setAttribute("aria-expanded", "false"))
    this.remember(null)
    // Its ring only after the keyboard (Escape, Space, Enter: a click from Enter has no detail), as for the settings;
    // back on the bar with the keyboard, the bar unfolds again with its names
    const closedWithKeyboard = event?.type === "keydown" || event?.detail === 0
    if (closedWithKeyboard) this.releaseToolbar()
    opener?.focus({ focusVisible: closedWithKeyboard })
  }

  // A page opened on #game-room-panel-… shows that panel by :target: it is opened here instead, and the address loses
  // its #, so that another icon never shows a second panel over it
  takeOverTargetedPanel() {
    const targetedPanel = this.panelTargets.find((panel) => `#${panel.id}` === window.location.hash)
    if (!targetedPanel) return null

    history.replaceState(history.state, "", window.location.pathname + window.location.search)
    return targetedPanel.id
  }

  get storageKey() {
    return `game_room_panel:${window.location.pathname}`
  }

  // Storage can be blocked (private window): the panels still open, only the room forgets which one
  rememberedPanelId() {
    try {
      return sessionStorage.getItem(this.storageKey)
    } catch {
      return null
    }
  }

  remember(panelId) {
    try {
      if (panelId) {
        sessionStorage.setItem(this.storageKey, panelId)
      } else {
        sessionStorage.removeItem(this.storageKey)
      }
    } catch {
      // Nothing to do: the room opens with no panel next time
    }
  }
}
