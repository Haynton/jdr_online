import { Controller } from "@hotwired/stimulus"
import SquareGrid, { cellSize } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { drawEventMark } from "map_editor/event_renderer"
import { boardZoomOf } from "map_editor/board_zoom_of"
import { showFloatingMessage } from "floating_messages"
import { tableLanguageHeaders } from "table_language"

// The map of the board in the game room, outside its editor (room_map_editor_controller.js), beside its zoom
// (board_zoom_controller.js) and its tokens (room_board_controller.js), on the frame of the room.
// For every page of the table: a new drawing of the map of the board, sent when the game master changes it
// (game_rooms/_board_layout, BoardLayoutSender), is drawn again in place, the view of each kept, and what stops a
// token follows (the blocked cells and sides read by the moves); not while the editor is open (it draws the map).
// The zoom and the hand of the board, from the bars of tools of the room and of the editor (Anthony's requests).
// For the game master (decisions of 29 November): a click on a trap of the board opens its menu, shown or hidden from
// the players, like in the map editor (under the menu of the token standing on it, if there is one), saved at once;
// a trap is dragged like a token (Anthony's request), its outline showing where it goes, saved when let go (a trap
// under a token stays: the token is dragged, room_board_controller.js)
const clickTolerance = 5
const ghostOpacity = 0.6

export default class extends Controller {
  static targets = ["map", "layout", "handButton", "eventMenu", "eventMenuTitle", "eventChoice", "eventFailedMessage"]
  static values = { eventUrl: String, eventMoveUrl: String, eventLabels: Object }

  initialize() {
    this.pressedPointers = new Set()
  }

  layoutTargetConnected(element) {
    if (!this.hasMapTarget || element.dataset.gameMapId !== this.mapTarget.dataset.gameMapId) return

    this.mapTarget.dataset.blockedCells = element.dataset.blockedCells
    this.mapTarget.dataset.blockedSides = element.dataset.blockedSides
    if (this.isEditing()) return
    if (this.mapTarget.dataset.mapPreviewLayoutValue !== element.dataset.layout) {
      this.mapTarget.dataset.mapPreviewLayoutValue = element.dataset.layout
    }
  }

  mapTargetDisconnected() {
    this.closeEventMenu()
  }

  isEditing() {
    return this.element.hasAttribute("data-editing-map")
  }

  // The hand and the zoom ----------------------------------------------------------------------------------------------

  toggleHand() {
    this.boardZoom()?.toggleHand()
    this.showHand()
  }

  // Every button of the hand, also when H toggles it (board-zoom:hand)
  showHand() {
    const isOn = String(Boolean(this.boardZoom()?.isHandOn))
    this.handButtonTargets.forEach((button) => button.setAttribute("aria-pressed", isOn))
  }

  zoomIn() {
    this.boardZoom()?.zoomIn()
  }

  zoomOut() {
    this.boardZoom()?.zoomOut()
  }

  showWholeMap() {
    this.boardZoom()?.showWholeMap()
  }

  boardZoom() {
    return this.hasMapTarget ? boardZoomOf(this.application, this.mapTarget) : null
  }

  // The menu of a trap -------------------------------------------------------------------------------------------------

  // A plain click on a trap of the board, outside the editor: its menu (room_board_controller.js opens the one of a
  // token standing on it first, this one comes under it)
  clickBoard(event) {
    if (this.isEditing() || this.mapTarget.closest("[data-moving-map]") || this.wasDragged(event)) return

    const cell = this.cellAt(event)
    const trap = cell && this.trapAt(this.currentLayout(), cell)
    if (!trap || !(trap.key in this.eventLabelsValue)) return this.closeEventMenu()

    this.menuEvent = trap
    this.eventMenuTitleTarget.textContent = this.eventLabelsValue[trap.key]
    this.eventChoiceTargets.forEach((choice) => {
      choice.setAttribute("aria-checked", String((choice.dataset.hidden === "true") === (trap.hidden !== false)))
    })
    this.eventMenuTarget.hidden = false
    this.placeEventMenu(event)
  }

  // The cell under the pointer, through the view of the board; nothing outside the grid
  cellAt(event) {
    const navigation = this.boardZoom()?.navigation
    if (!navigation) return null

    const { mapPreviewColumnsValue: columns, mapPreviewRowsValue: rows } = this.mapTarget.dataset
    const grid = new SquareGrid(Number(columns), Number(rows))
    const side = grid.nearestSide(navigation.pointAt(event))
    return grid.inside(side.column, side.row) ? [side.column, side.row] : null
  }

  wasDragged(event) {
    const [pressedX, pressedY] = this.pressedAt ?? [event.clientX, event.clientY]
    return Math.hypot(event.clientX - pressedX, event.clientY - pressedY) > clickTolerance
  }

  notePress(event) {
    this.pressedAt = [event.clientX, event.clientY]
  }

  // Under the menu of the token when it is open, next to the pointer otherwise
  placeEventMenu(event) {
    const room = this.element.getBoundingClientRect()
    const tokenMenu = this.element.querySelector("[data-room-board-target=tokenMenu]:not([hidden])")
    if (tokenMenu) {
      this.eventMenuTarget.style.left = tokenMenu.style.left
      this.eventMenuTarget.style.top = `${tokenMenu.offsetTop + tokenMenu.offsetHeight + 8}px`
      return
    }
    const menuWidth = this.eventMenuTarget.offsetWidth || 224
    const left = Math.min(event.clientX + 12, room.right - menuWidth - 12)
    this.eventMenuTarget.style.left = `${left - room.left}px`
    this.eventMenuTarget.style.top = `${event.clientY - room.top}px`
  }

  async chooseEventState(event) {
    const trap = this.menuEvent
    if (!trap) return

    const body = new FormData()
    body.append("column", trap.column)
    body.append("row", trap.row)
    body.append("hidden", event.currentTarget.dataset.hidden)
    this.closeEventMenu()
    const response = await fetch(this.eventUrlValue, { method: "PATCH", body, headers: requestHeaders() })
      .catch(() => null)
    if (!response?.ok) showFloatingMessage(this.eventFailedMessageTarget)
  }

  // A trap dragged --------------------------------------------------------------------------------------------------

  // A press on a trap without a token on it, outside the editor, with nothing in hand. A second finger is a pinch of
  // the board (board_zoom_controller.js): the drag stops there
  pressTrap(event) {
    this.pressedPointers.add(event.pointerId)
    if (this.pressedPointers.size > 1) return this.cancelTrapDrag()
    if (event.button !== 0 || this.isEditing() || this.element.hasAttribute("data-placing")) return
    if (this.mapTarget.closest("[data-moving-map]")) return

    const cell = this.cellAt(event)
    if (!cell || this.tokenStandsOn(cell)) return

    const trap = this.trapAt(this.currentLayout(), cell)
    if (trap) this.trapDrag = { from: cell, to: null }
  }

  dragTrap(event) {
    if (!this.trapDrag || !this.wasDragged(event)) return

    const cell = this.cellAt(event)
    const { from } = this.trapDrag
    if (!cell || this.trapAt(this.currentLayout(), cell) && !sameCell(cell, from)) return

    this.closeEventMenu()
    this.trapDrag.to = sameCell(cell, from) ? null : cell
    this.drawTrapGhost(cell)
  }

  // Shown moved at once, saved; refused, the trap comes back where the server has it
  async dropTrap(event) {
    this.pressedPointers.delete(event.pointerId)
    const drag = this.trapDrag
    this.cancelTrapDrag()
    if (!drag?.to) return

    this.moveTrapOnTheMap(drag.from, drag.to)
    const body = new FormData()
    const [column, row] = drag.from
    const [toColumn, toRow] = drag.to
    Object.entries({ column, row, to_column: toColumn, to_row: toRow }).forEach(([key, value]) => body.append(key, value))
    const response = await fetch(this.eventMoveUrlValue, { method: "PATCH", body, headers: requestHeaders() })
      .catch(() => null)
    if (response?.ok) return

    this.drawSentLayout()
    showFloatingMessage(this.eventFailedMessageTarget)
  }

  cancelTrapDrag(event) {
    if (event?.type === "pointercancel") this.pressedPointers.delete(event.pointerId)
    this.trapDrag = null
    if (this.hasMapTarget) this.mapTarget.querySelector("[data-trap-ghost]")?.remove()
  }

  drawTrapGhost([column, row]) {
    this.mapTarget.querySelector("[data-trap-ghost]")?.remove()
    const ghost = createSvgElement("g", { "data-trap-ghost": "", "pointer-events": "none", opacity: ghostOpacity },
                                   this.mapTarget)
    drawEventMark(ghost, (column + 0.5) * cellSize, (row + 0.5) * cellSize)
  }

  moveTrapOnTheMap(from, [column, row]) {
    const layout = this.currentLayout()
    const trap = this.trapAt(layout, from)
    Object.assign(trap, { column, row })
    this.mapTarget.dataset.mapPreviewLayoutValue = JSON.stringify(layout)
  }

  drawSentLayout() {
    const sent = this.layoutTargets.find((element) => element.dataset.gameMapId === this.mapTarget.dataset.gameMapId)
    if (sent) this.mapTarget.dataset.mapPreviewLayoutValue = sent.dataset.layout
  }

  currentLayout() {
    return JSON.parse(this.mapTarget.dataset.mapPreviewLayoutValue)
  }

  trapAt(layout, cell) {
    return (layout.events ?? []).find((placed) => sameCell([placed.column, placed.row], cell))
  }

  // A token in play on the cell (the tokens of the page of the game master, game_rooms/_board_tokens)
  tokenStandsOn(cell) {
    const element = this.element.querySelector("[data-room-board-target=tokens]")
    const tokens = element ? JSON.parse(element.dataset.tokens) : []
    return tokens.some((token) => sameCell([token.column, token.row], cell))
  }

  closeEventMenu() {
    this.menuEvent = null
    if (this.hasEventMenuTarget) this.eventMenuTarget.hidden = true
  }

  closeEventMenuOutside(event) {
    if (!this.menuEvent || this.eventMenuTarget.contains(event.target)) return
    if (this.hasMapTarget && this.mapTarget.contains(event.target)) return

    this.closeEventMenu()
  }
}

function sameCell([column, row], [otherColumn, otherRow]) {
  return column === otherColumn && row === otherRow
}

function requestHeaders() {
  return { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content, ...tableLanguageHeaders() }
}
