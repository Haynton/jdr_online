import { Controller } from "@hotwired/stimulus"
import SquareGrid from "map_editor/square_grid"
import BoardView from "map_editor/board_view"
import BoardNavigation from "map_editor/board_navigation"
import { isTyping } from "map_editor/typing"

const islandsReach = 88
const raiseMargin = 16
const mainButton = 0
const middleButton = 1

export default class extends Controller {
  static targets = ["map"]
  static values = { columns: Number, rows: Number }

  connect() {
    // The zoom and the moves of the map, the same as in the map editor (map_editor/board_navigation.js)
    const view = new BoardView(new SquareGrid(this.columnsValue, this.rowsValue))
    this.navigation = new BoardNavigation(this.mapTarget, view)
    this.activePointers = new Map()
    this.fitToBoard()
    this.resizeObserver = new ResizeObserver(() => this.fitToBoard())
    this.resizeObserver.observe(this.mapTarget)
  }

  disconnect() {
    this.resizeObserver.disconnect()
  }

  // A grid of another size (the map editor of the game room): the whole map shown again
  columnsValueChanged() {
    this.useGridSize()
  }

  rowsValueChanged() {
    this.useGridSize()
  }

  useGridSize() {
    if (!this.navigation) return

    this.navigation.view = new BoardView(new SquareGrid(this.columnsValue, this.rowsValue))
    this.fitToBoard()
  }

  fitToBoard() {
    const { width, height } = this.mapTarget.getBoundingClientRect()
    if (!width || !height) return

    this.navigation.resize(width, height, { top: islandsReach, right: islandsReach,
                                            bottom: islandsReach + (this.raisedBy ?? 0), left: islandsReach })
  }

  // Something opened over the bottom of the board (the hand of spells): the map rises until no token is left under
  // it, as far as its edge allows, and comes back down once it closes
  keepClearOf({ detail: { cover } }) {
    if (!cover) return this.comeBackDown()
    if (this.raisedBy) return

    const top = cover.getBoundingClientRect().top
    const hidden = [...this.mapTarget.querySelectorAll("[data-board-token-id]")]
      .map((token) => token.getBoundingClientRect()).filter((box) => box.bottom > top && box.top < window.innerHeight)
    if (hidden.length === 0) return

    const view = this.navigation.view
    const centerBefore = view.centerY
    this.raisedBy = Math.max(...hidden.map((box) => box.bottom)) - top + raiseMargin
    this.fitToBoard()
    view.moveByPixels(0, -this.raisedBy)
    this.navigation.show()
    this.raisedUnits = view.centerY - centerBefore
  }

  comeBackDown() {
    if (!this.raisedBy) return

    this.navigation.view.centerY -= this.raisedUnits
    this.raisedBy = null
    this.fitToBoard()
  }

  zoomIn() {
    this.navigation.zoomIn()
  }

  zoomOut() {
    this.navigation.zoomOut()
  }

  showWholeMap() {
    this.navigation.showWholeMap()
  }

  zoomOrMoveWithWheel(event) {
    this.navigation.wheel(event)
  }

  startGesture(event) {
    this.navigation.startGesture(event)
  }

  zoomWithGesture(event) {
    this.navigation.gesture(event)
  }

  pressPointer(event) {
    this.activePointers.set(event.pointerId, [event.clientX, event.clientY])
    this.mapTarget.setPointerCapture(event.pointerId)
    if (this.activePointers.size === 2) return this.navigation.startPinch(this.activePointers)
    if (!this.movesTheMap(event)) return

    event.preventDefault()
    this.navigation.startMoving(event)
  }

  movePointer(event) {
    if (!this.activePointers.has(event.pointerId)) return

    this.activePointers.set(event.pointerId, [event.clientX, event.clientY])
    if (this.navigation.isPinching()) return this.navigation.pinch(this.activePointers)
    if (this.navigation.isMoving()) this.navigation.move(event)
  }

  releasePointer(event) {
    this.activePointers.delete(event.pointerId)
    if (this.activePointers.size < 2) this.navigation.stopPinch()
    this.navigation.stopMoving()
  }

  movesTheMap(event) {
    if (event.button === middleButton) return true

    return event.button === mainButton && this.element.hasAttribute("data-moving-map")
  }

  enterMap() {
    this.isPointerOverMap = true
  }

  leaveMap() {
    this.isPointerOverMap = false
  }

  holdSpace(event) {
    if (!this.isPointerOverMap || isTyping(event)) return

    event.preventDefault()
    this.isSpaceHeld = true
    this.showMovingState()
  }

  releaseSpace(event) {
    if (!this.isSpaceHeld) return

    event.preventDefault()
    this.isSpaceHeld = false
    this.showMovingState()
  }

  toggleHand() {
    this.isHandOn = !this.isHandOn
    this.showMovingState()
  }

  toggleHandWithKey(event) {
    if (isTyping(event) || event.ctrlKey || event.metaKey || event.altKey) return

    this.toggleHand()
  }

  showMovingState() {
    this.element.toggleAttribute("data-moving-map", Boolean(this.isHandOn || this.isSpaceHeld))
    // The buttons of the hand are in the bars of tools of the room (room_map_tools_controller.js#showHand)
    this.dispatch("hand", { detail: { on: Boolean(this.isHandOn) } })
  }
}
