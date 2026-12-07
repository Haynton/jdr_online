import { Controller } from "@hotwired/stimulus"
import SquareGrid from "map_editor/square_grid"
import BoardView from "map_editor/board_view"
import DrawingHistory from "map_editor/drawing_history"
import MapLayout from "map_editor/map_layout"
import { renderMap } from "map_editor/map_renderer"
import { renderPicture } from "map_editor/picture_renderer"
import { readEdgeColor } from "map_editor/picture_color"
import { renderBlockedCells, renderNaturalBlocks } from "map_editor/blocked_renderer"
import { naturalBlocks } from "map_editor/passage"
import { renderTokens } from "map_editor/token_renderer"
import { renderEvents } from "map_editor/event_renderer"
import { defaultPicture, fittedPicture, isFitted, rowsOverPicture, sliders } from "map_editor/picture_settings"
import { addMapPatterns } from "map_editor/patterns"
import BoardNavigation from "map_editor/board_navigation"
import { isTyping } from "map_editor/typing"
import { voidGround } from "map_editor/palette"
import { edgeOf, doorKey } from "map_edges"
import { drawToolSwatch } from "map_editor/tool_swatches"
import { confirmWithDialog } from "confirm_dialog"
import { mapToolOf, worksOnPicture } from "map_tools"
import { pointerMarks } from "map_editor/pointer_marks"
import { showPlacedCharacters } from "map_editor/placed_characters"
import CarriedObject from "map_editor/carried_object"
import { gridSizeFor } from "map_editor/grid_size"
import { fitsKeepalive } from "map_editor/save_body"

// The map editor (the page of a map in « Mes cartes », laid out like the prototype): the game master picks a tool (a
// floor, a wall or a door, the eraser), then paints the cells or the sides of the board with the pointer. Each stroke
// is saved in the background once the pointer is released (MapTemplates::LayoutsController), one save at a time; only a
// failure is said, on the bar. The board fills its room and shows the whole map at first; the wheel (or a pinch of the
// touchpad, or of two fingers) zooms around the pointer, the space bar held or the middle button (or two fingers) moves
// the map, the buttons of the bar zoom too. Undo and Redo (and their keys) go back through the strokes, Clear
// everything empties the board (undone like a stroke). An object is put with a click, in the direction chosen by Turn
// (R); a click on an object put turns it; Take object away or Delete takes it (or a wall) away; a right click or Escape
// puts the tool down, and with no tool in hand an object put is dragged elsewhere. The number of columns of the bar
// resizes the grid, the rows following to keep its proportions (Anthony's request): cells added or taken away on the
// right and at the bottom, asked first when something drawn would go, undone like a stroke. The bar says when the
// drawing was saved. On a map of a table, the brush « Zones bloquantes » paints the cells no token stands on, drawn or
// on a picture (the first cell of the stroke says whether it paints or takes the paint away), and the tab Jetons puts
// the tokens of its non-player characters and enemies (one a cell, never on a cell blocked or without floor, each
// creature once a map; a token clicked again goes), or of any creature of the bestiary, copied into the table at each
// token put (the server copies it: one creature, one sheet, docs/fiches-creatures.md). The board and the tools are
// rendered hidden and shown here: without JavaScript there is nothing to draw with
// The tools that act on a map played on a picture: elsewhere, dragging on it moves the map
// How close to a side Delete must be to take its wall away
const deletingReach = 6
// No tool in hand, after a right click (Anthony's request: a chair put, no more chairs): a click does nothing
const noTool = { kind: "none" }
// The tools that only take away: clicked again, they give back the tool used before them (Anthony's request)
// The tools of the bar left by clicking them again: the tool used before comes back
const toolsLeftByClickingAgain = ["eraser", "remover", "hand", "blocker"]
// The narrowest screen a blank map takes the shape of: from 768 px, where the panel stands on the right
const smallestFittingScreen = 768
const deletingKeys = ["Delete", "Backspace"]
// The room kept between the floating pieces and the map, in pixels
const floatingRoom = 8
const clickTolerance = 5

export default class extends Controller {
  static targets = ["board", "drawing", "pointerMarks", "toolbar", "tool", "swatch", "status", "figures",
                     "undoButton", "redoButton", "clearButton", "rotationLabel", "columnsInput", "rowsCount",
                     "saveState", "zoomButtons", "makingChoice", "drawingPanel", "picturePanel",
                     "drawingTools", "cellPixels", "pictureSlider", "gridSize", "tableTokens", "tableTokensEmpty",
                     "tokenTemplate", "brushButton", "tokenMenu", "tokenStateChoice"]
  static values = { layout: Object, columns: Number, rows: Number, url: String, saveFailedMessage: String,
                    figureLabels: Object, rotationLabel: String, brushLabel: String, brushHint: String, savingLabel: String, savedLabel: String,
                    shrinkQuestion: String, clearQuestion: String, pictureUrl: String,
                    tokenCharacters: Object, eventLabels: Object, creatureUrl: String, copyFailedMessage: String,
                    pageScrolls: Boolean, openingCellPixels: Number, openingRows: Number }

  connect() {
    this.grid = new SquareGrid(this.columnsValue, this.rowsValue)
    this.layout = new MapLayout(this.layoutValue, this.grid)
    // An event its game no longer declares is not drawn (the server takes it away at the next save)
    this.layout.events = this.layout.events.filter((event) => event.key in this.eventLabelsValue)
    this.placementRotation = 0
    this.brushSize = 1
    // The proportions of the grid as it was opened: a resize keeps them, without drifting from rounding to rounding
    this.gridRatio = this.rowsValue / this.columnsValue
    this.history = new DrawingHistory()
    // The first floor: the eraser comes first in the page, on the bar
    this.tool = this.firstFloorTool()
    this.navigation = new BoardNavigation(this.boardTarget, new BoardView(this.grid))
    this.activePointers = new Map()
    this.boardResizeObserver = new ResizeObserver(() => this.resizeView())
    this.boardResizeObserver.observe(this.boardTarget)
    this.drawEverything()
  }

  // The proportions of the picture of the map, known once it is loaded: it is drawn then. Also when a new picture
  // comes back with the page refreshed by morphing (sent from the tab Image), which does not connect the editor again.
  // Once it is loaded, a grid that is not laid over it yet is laid over it at once (decision of 29 November: before,
  // only a new picture did, and an editor opened on a picture whose grid did not follow it waited for a click on « + »
  // or « − »); on opening, only when nothing would fall out of the new grid, so that opening a map never takes away a
  // token or a blocked zone
  pictureUrlValueChanged() {
    this.pictureRatio = null
    this.pictureWidthInPixels = null
    this.pictureGround = null
    if (!this.pictureUrlValue) return this.layout && this.render()

    // The ground around the grid in the color of the edges of the picture (Anthony's request)
    const url = this.pictureUrlValue
    readEdgeColor(url, (color) => {
      if (!color || url !== this.pictureUrlValue) return

      this.pictureGround = color
      if (this.layout) this.render()
    })

    const isNewPicture = Boolean(this.layout)
    const picture = new Image()
    picture.addEventListener("load", () => {
      this.pictureRatio = picture.naturalHeight / picture.naturalWidth
      this.pictureWidthInPixels = picture.naturalWidth
      if (!this.layout) return
      if (this.layGridOverPicture({ evenIfCropped: isNewPicture })) return

      this.render()
      this.showPictureSettings()
    })
    picture.src = this.pictureUrlValue
  }

  // On a map played on a picture, its grid laid over it when it is not yet (its cells across kept). A picture just sent
  // fits it even if something falls out (evenIfCropped: undone like a stroke). Whether it was
  layGridOverPicture({ evenIfCropped }) {
    if (!this.pictureFollowsGrid()) return false
    const columns = this.grid.columns
    const fitted = isFitted(this.layout.picture, columns) && this.grid.rows === rowsOverPicture(columns, this.pictureRatio)
    if (fitted) return false
    const size = this.sizeFor(columns)
    if (!evenIfCropped && this.layout.hasSomethingOutside(size.columns, size.rows)) return false

    this.changeGridSize(columns)
    return true
  }

  disconnect() {
    this.boardResizeObserver.disconnect()
  }

  // Also after a refresh by morphing (renaming the map), which puts back the page as the server drew it: hidden, the
  // board empty. What is drawn stays in this controller
  drawEverything() {
    this.boardTarget.style.backgroundColor = voidGround
    this.boardTarget.querySelector("defs")?.remove()
    addMapPatterns(this.boardTarget)
    this.swatchTargets.forEach((swatch) => drawToolSwatch(swatch, this.tokenCharactersValue))
    this.showRotation()
    this.showSize()
    this.saveStateTarget.textContent = this.lastSaveState ?? ""
    this.pressCurrentTool()
    this.showBrushSize()
    this.render()
    this.showHistory()
    // An <svg> has no hidden property (only HTML elements do): the attribute itself is taken away
    this.boardTarget.removeAttribute("hidden")
    this.toolbarTarget.hidden = false
    this.zoomButtonsTarget.hidden = false
    this.gridSizeTarget.hidden = false
    this.resizeView()
  }

  resizeView() {
    if (!this.boardTarget.clientWidth || !this.boardTarget.clientHeight) return
    if (this.fitBlankMapToBoard()) return

    this.navigation.resize(this.boardTarget.clientWidth, this.boardTarget.clientHeight, this.floatingInsets())
    this.zoomInOnOpening()
  }

  // The home page opens on its drawing, whatever the height of the screen (openingRows), in cells big enough for a
  // finger on a phone (openingCellPixels)
  zoomInOnOpening() {
    if (this.openedZoomedIn || !this.openingCellPixelsValue) return

    this.openedZoomedIn = true
    const cellPixelsForTheRows = this.openingRowsValue ? this.boardTarget.clientHeight / this.openingRowsValue : 0
    this.navigation.zoomInForCellsOf(Math.max(this.openingCellPixelsValue, cellPixelsForTheRows))
  }

  // A map still empty, drawn, takes the shape of the room it is shown in the first time it is drawn (decision of
  // 29 November: the map left empty bands on the sides of the board): its cells across kept, its rows following the
  // proportions of the board. Saved, never a step to undo; once something is drawn, its size changes only with
  // « Grille ». Not on a narrow screen (a phone in portrait would make it a tall strip, kept on a computer too).
  // Whether it was resized
  fitBlankMapToBoard() {
    if (this.blankMapChecked) return false
    this.blankMapChecked = true
    if (this.layout.isPicture() || !this.layout.isEmpty()) return false
    if (window.innerWidth < smallestFittingScreen) return false

    this.gridRatio = this.boardTarget.clientHeight / this.boardTarget.clientWidth
    const size = this.sizeFor(this.grid.columns)
    if (size.rows === this.grid.rows) return false

    this.useGridSize(size)
    this.render()
    this.save()
    return true
  }

  // How far the map may move past its edges: as far as the floating pieces reach over it (data-floating-side, each
  // from the side it stands against: the islands at the top, the bar of tools on the left, the panel on the right, the
  // grid and the help at the bottom), a little room beyond them so that a cell is not drawn against their edge. The
  // same margin on the four sides (decision: any cell can come out from under any of them)
  floatingInsets() {
    const board = this.boardTarget.getBoundingClientRect()
    const reach = (piece) => {
      if (piece.offsetParent === null) return 0

      // The side it stands against is the one it reaches least far from (on a phone the panel lies at the bottom)
      const box = piece.getBoundingClientRect()
      const distance = Math.min(box.bottom - board.top, box.right - board.left, board.right - box.left,
                                board.bottom - box.top)
      return Math.max(0, distance + floatingRoom)
    }
    const margin = Math.max(0, ...[...this.element.querySelectorAll("[data-floating-side]")].map(reach))
    return { top: margin, right: margin, bottom: margin, left: margin }
  }


  // The zoom and the moves of the map (map_editor/board_navigation.js, shared with the board of the game room)
  zoomIn() {
    this.navigation.zoomIn()
  }

  zoomOut() {
    this.navigation.zoomOut()
  }

  showWholeMap() {
    this.navigation.showWholeMap()
  }

  // In a page that scrolls (the home page), the wheel scrolls it: only a pinch or Ctrl zooms the map
  zoomOrMoveWithWheel(event) {
    if (this.pageScrollsValue && !event.ctrlKey) return

    this.navigation.wheel(event)
  }

  startGesture(event) {
    this.navigation.startGesture(event)
  }

  zoomWithGesture(event) {
    this.navigation.gesture(event)
  }

  // The space bar held over the board moves the map instead of drawing, as in drawing apps. Not while typing, nor
  // while the pointer is elsewhere: space still presses a focused button. In a page that scrolls, space scrolls it
  holdSpace(event) {
    if (this.pageScrollsValue || !this.isPointerOverBoard || isTyping(event)) return

    event.preventDefault()
    this.isSpaceHeld = true
    this.showBoardCursor()
  }

  releaseSpace(event) {
    if (!this.isSpaceHeld) return

    event.preventDefault()
    this.isSpaceHeld = false
    this.showBoardCursor()
  }

  enterBoard() {
    this.isPointerOverBoard = true
  }

  // The eraser or Take object away, clicked again while in use, gives back the tool used before it (the first floor
  // at first): the pointer goes back to drawing
  chooseTool(event) {
    const chosenTool = toolOf(event.currentTarget)
    if (isSameTool(chosenTool, this.tool) && toolsLeftByClickingAgain.includes(chosenTool.kind)) {
      return this.useTool(this.toolBeforeTakingAway ?? this.firstFloorTool())
    }
    if (!toolsLeftByClickingAgain.includes(this.tool.kind)) this.toolBeforeTakingAway = this.tool
    this.useTool(chosenTool)
  }

  // A right click on the map puts the tool down: nothing is pressed on the bar, a click does nothing
  dropToolWithRightClick(event) {
    event.preventDefault()
    this.finishStroke()
    this.useTool(noTool)
  }

  // Julien's request. A field, a window, the help, the menu of a cell and a drag keep the key for themselves
  dropToolWithEscape(event) {
    if (event.key !== "Escape" || isTyping(event) || this.tokenMenuCell || this.press) return
    if (this.keysBelongToThePage()) return
    if (document.querySelector("dialog[open]") || this.isHelpOpen()) return

    this.finishStroke()
    this.useTool(noTool)
  }

  // In a page that scrolls (the home page), the editor is one part of it: its keys act only while it is pointed at
  // or holds the focus, Cmd + Z elsewhere is left to the page
  keysBelongToThePage() {
    if (!this.pageScrollsValue) return false

    return !this.element.matches(":hover") && !this.element.contains(document.activeElement)
  }

  // Read before the help closes itself on the same key (the action listens in the capture phase)
  isHelpOpen() {
    return document.getElementById("map-editor-help")?.hidden === false
  }

  useTool(tool) {
    this.closeTokenMenu()
    this.putCarriedObjectBack()
    this.tool = tool
    this.pressCurrentTool()
    // Only the marks of the tool put down go: the pointer may still be over the map (Delete after Escape), unless the
    // new tool only moves the map
    this.pointerMarksTarget.replaceChildren()
    this.isPointerOverBoard = Boolean(this.pointerCell) && !this.pointerOnlyMovesTheMap()
    this.showBoardCursor()
    // What blocks by itself shows while the blocked zones are painted
    if (tool.kind === "blocker" || this.wasPaintingBlocked) this.render()
    this.wasPaintingBlocked = tool.kind === "blocker"
  }

  // H chooses the hand, or leaves it (Anthony's request: with a mouse, holding space was a chore). Not while typing
  chooseHandWithKey(event) {
    if (isTyping(event) || event.ctrlKey || event.metaKey || event.altKey || this.keysBelongToThePage()) return

    this.toolTargets.find((button) => button.dataset.toolKind === "hand")?.click()
  }

  firstFloorTool() {
    return toolOf(this.toolTargets.find((button) => button.dataset.toolKind === "floor"))
  }

  // The help, from the row of tools of a phone: its own controller opens it (map-editor:help, map_help_controller.js)
  openHelp() {
    this.dispatch("help")
  }

  // The side of the square the brush paints at each cell (the floors, the blocked zones, the eraser, Take object
  // away; the walls stay one side at a time): the button of the bar of tools gives the next size at each click
  nextBrushSize(event) {
    const sizes = JSON.parse(event.currentTarget.dataset.brushSizes)
    this.brushSize = sizes[(sizes.indexOf(this.brushSize) + 1) % sizes.length]
    this.showBrushSize()
  }

  showBrushSize() {
    const button = this.brushButtonTarget
    const label = this.brushLabelValue.replaceAll("__size__", this.brushSize)
    button.querySelector("[data-brush-mark]").textContent = this.brushSize
    button.querySelector("[data-brush-label]").textContent = label
    button.setAttribute("aria-label", label)
    button.title = this.brushHintValue.replaceAll("__size__", this.brushSize)
  }

  pressCurrentTool() {
    this.toolTargets.forEach((button) => {
      const isCurrent = button.dataset.toolKind === this.tool.kind && button.dataset.toolKey === this.tool.key
      button.setAttribute("aria-pressed", isCurrent)
    })
    this.showBoardCursor()
  }

  // The middle button, the space bar held, the hand, or the main button on a map played on a picture (nothing to draw
  // there but the blocked zones)
  movesTheMap(event) {
    if (event.button === 1 || this.isSpaceHeld) return true

    return event.button === 0 && (this.tool.kind === "hand" || this.picturePansTheMap())
  }

  handsFree() {
    return this.tool === noTool || this.picturePansTheMap()
  }

  picturePansTheMap() {
    return this.layout.isPicture() && !worksOnPicture(this.tool.kind)
  }

  // Then the marks of the tools and Delete do nothing
  pointerOnlyMovesTheMap() {
    return this.picturePansTheMap() || this.tool.kind === "hand"
  }

  // A hand over the map while it can be moved (the hand, the space bar held, a map played on a picture), a closed
  // hand while it moves, the cross of drawing otherwise
  showBoardCursor() {
    this.boardTarget.style.cursor = this.boardCursor()
  }

  // The open hand shows what can be dragged with no tool in hand
  boardCursor() {
    if (this.navigation.isMoving() || this.press?.moved) return "grabbing"
    const movesTheMap = this.pointerOnlyMovesTheMap() || this.isSpaceHeld
    return movesTheMap || (this.handsFree() && this.isOverDraggable()) ? "grab" : ""
  }

  // Read again when the cursor is shown, so that Delete or Undo under a still pointer shows at once
  followCellUnderPointer(event) {
    this.lastPoint = this.boardPoint(event)
    this.pointerCell = this.grid.cellAt(...this.lastPoint)
    this.showBoardCursor()
  }

  isOverDraggable() {
    return Boolean(this.pointerCell && this.layout.draggableAt(...this.pointerCell))
  }

  // One finger or the main button draws; a second finger turns the stroke into a pinch; the middle button, or the
  // space bar held, moves the map
  startStroke(event) {
    this.boardTarget.setPointerCapture(event.pointerId)
    this.activePointers.set(event.pointerId, [event.clientX, event.clientY])
    if (this.activePointers.size === 2) return this.startPinch()
    this.closeTokenMenu()
    // With no tool in hand, a token, a trap or an object is dragged, or the menu of a token or a trap opens (Anthony's
    // request); on a picture, a tool of the drawing in hand (the first floor, at the opening) counts as none
    if (this.handsFree() && event.button === 0 && !this.isSpaceHeld && this.pressCell(event)) return
    // On a picture there is nothing to draw: dragging moves the map
    if (this.movesTheMap(event)) {
      // The middle button would otherwise start the scrolling of the browser
      event.preventDefault()
      this.navigation.startMoving(event)
      this.showBoardCursor()
      return
    }
    if (event.button !== 0 || this.tool === noTool) return

    this.stroke = { changed: false, removing: null, hasApplied: false, before: this.layout.snapshot() }
    this.applyTool(event)
    if (this.carried && this.stroke.changed) this.putCarriedObjectDown()
  }

  continueStroke(event) {
    if (this.activePointers.has(event.pointerId)) this.activePointers.set(event.pointerId, [event.clientX, event.clientY])
    if (this.navigation.isPinching()) return this.navigation.pinch(this.activePointers)
    if (this.navigation.isMoving()) return this.navigation.move(event)
    if (this.press) return this.dragCellContent(event)
    if (this.stroke) this.applyTool(event)
    this.markPointer(event)
  }

  endStroke(event) {
    this.activePointers.delete(event.pointerId)
    if (this.activePointers.size < 2) this.navigation.stopPinch()
    this.navigation.stopMoving()
    this.finishStroke()
    if (this.press) this.releaseCell(event)
    this.followCellUnderPointer(event)
  }

  pressCell(event) {
    const [column, row] = this.grid.cellAt(...this.boardPoint(event))
    const content = this.layout.draggableAt(column, row)
    if (!content) return false

    event.preventDefault()
    if (content.kind === "object") return this.takeObjectInHand(column, row, event)
    this.press = { ...content, cell: [column, row], start: [content.dragged.column, content.dragged.row],
                   at: [event.clientX, event.clientY], before: this.layout.snapshot(), moved: false }
    return true
  }

  // From the cell it was taken by: a large object keeps its grip
  dragCellContent(event) {
    const { dragged, cell, start, at } = this.press
    if (Math.hypot(event.clientX - at[0], event.clientY - at[1]) <= clickTolerance) return

    const [pointerColumn, pointerRow] = this.grid.cellAt(...this.boardPoint(event))
    const column = start[0] + pointerColumn - cell[0]
    const row = start[1] + pointerRow - cell[1]
    if ((column === dragged.column && row === dragged.row) || !this.layout.mayMove(this.press, column, row)) return

    Object.assign(dragged, { column, row })
    this.press.moved = true
    this.render()
  }

  // One click on an object put takes it back in hand, as the tool of its kind (map_editor/carried_object.js)
  takeObjectInHand(column, row, event) {
    const carried = CarriedObject.takeAt(this.layout, column, row)
    this.useTool(carried.tool)
    this.carried = carried
    this.rotationBeforeCarrying = this.placementRotation
    this.placementRotation = carried.rotation
    this.showRotation()
    this.render()
    this.markPointer(event)
    return true
  }

  // Put where the click was: one step of the history with its taking, then the tool is put down
  putCarriedObjectDown() {
    this.stroke.before = this.carried.before
    this.finishStroke()
    this.forgetCarriedObject()
    this.useTool(noTool)
  }

  // Put down anywhere else, it goes back where it was
  putCarriedObjectBack() {
    if (!this.carried) return

    this.carried.putBack(this.layout)
    this.forgetCarriedObject()
    this.render()
  }

  // Delete with an object in hand: it goes, as if taken away where it stood
  throwCarriedObjectAway(event) {
    event.preventDefault()
    const { before } = this.carried
    this.forgetCarriedObject()
    this.useTool(noTool)
    this.render()
    this.keepChange(before)
  }

  forgetCarriedObject() {
    this.carried = null
    this.placementRotation = this.rotationBeforeCarrying
    this.showRotation()
  }

  // The menu belongs to the tokens and the traps only
  releaseCell(event) {
    const { cell, moved, before, kind } = this.press
    this.press = null
    if (moved) return this.keepChange(before)
    if (this.hasTokenMenuTarget && kind !== "object") this.openTokenMenu(...cell, event)
  }

  // The menu of a cell: its token, then its event (a token standing on a trap shows both), each shown or hidden from
  // the players; named for screen readers after what it holds
  openTokenMenu(column, row, event) {
    this.tokenMenuCell = [column, row]
    const token = this.layout.tokenAt(column, row)
    const mapEvent = this.layout.eventAt(column, row)
    const titles = { token: token && (this.tokenCharactersValue[token.character_id]?.name ?? ""),
                     event: mapEvent && (this.eventLabelsValue[mapEvent.key] ?? "") }
    this.tokenMenuTarget.querySelectorAll("[data-menu-part]").forEach((part) => {
      part.hidden = titles[part.dataset.menuPart] === undefined
      part.querySelector("[data-menu-title]").textContent = titles[part.dataset.menuPart] ?? ""
    })
    this.tokenMenuTarget.querySelector("[data-menu-separator]").hidden = !(token && mapEvent)
    const nameKey = token && mapEvent ? "bothLabel" : (token ? "tokenLabel" : "eventLabel")
    this.tokenMenuTarget.setAttribute("aria-label", this.tokenMenuTarget.dataset[nameKey])
    this.tokenStateChoiceTargets.forEach((choice) => {
      const hidden = choice.dataset.kind === "token" ? this.layout.tokenStartsHidden(column, row)
        : this.layout.eventHidden(column, row)
      choice.setAttribute("aria-checked", String((choice.dataset.hidden === "true") === hidden))
    })
    this.placeTokenMenuAt(event)
    this.tokenMenuTarget.hidden = false
    this.tokenStateChoiceTargets.find((choice) => choice.ariaChecked === "true" && !choice.closest("[hidden]"))
      ?.focus({ focusVisible: false })
  }

  placeTokenMenuAt(event) {
    const room = this.tokenMenuTarget.parentElement.getBoundingClientRect()
    const menuWidth = this.tokenMenuTarget.offsetWidth || 256
    const left = Math.min(event.clientX - room.left + floatingRoom, room.width - menuWidth - floatingRoom)
    this.tokenMenuTarget.style.left = `${Math.max(floatingRoom, left)}px`
    this.tokenMenuTarget.style.top = `${event.clientY - room.top}px`
  }

  chooseTokenState(event) {
    const [column, row] = this.tokenMenuCell
    const before = this.layout.snapshot()
    const hidden = event.currentTarget.dataset.hidden === "true"
    const changed = event.currentTarget.dataset.kind === "event" ? this.layout.hideEvent(column, row, hidden)
      : this.layout.startTokenHidden(column, row, hidden)
    if (changed) {
      this.render()
      this.keepChange(before)
    }
    this.closeTokenMenu()
  }

  closeTokenMenu() {
    this.tokenMenuCell = null
    if (this.hasTokenMenuTarget) this.tokenMenuTarget.hidden = true
  }

  finishStroke() {
    if (this.stroke?.changed) this.keepChange(this.stroke.before)
    this.stroke = null
  }

  // A change made: it can be undone, and it is saved
  keepChange(before) {
    this.history.record(before)
    this.showHistory()
    this.save()
  }

  // Not while something is dragged: the map given back would no longer hold it
  undo() {
    if (this.press) return

    if (this.carried) this.useTool(noTool)
    this.goBackTo(this.history.undo(this.layout.snapshot()))
  }

  redo() {
    if (this.press) return

    if (this.carried) this.useTool(noTool)
    this.goBackTo(this.history.redo(this.layout.snapshot()))
  }

  goBackTo(snapshot) {
    if (!snapshot) return

    this.closeTokenMenu()
    this.useGridSize(this.layout.restore(snapshot))
    this.render()
    this.showHistory()
    this.save()
  }

  // Drawn or on a picture: the drawing is kept either way, the tokens are taken off (MapLayout#removeTokens), the
  // change is undone like a stroke, tokens included. On a picture, the grid is laid over it, in the same step
  async chooseMaking(event) {
    const before = this.layout.snapshot()
    const leavesTheDrawing = event.target.value === "picture" && !this.layout.isPicture()
    if (leavesTheDrawing) this.drawingBeforePicture = this.layout.keptDrawing()
    this.layout.mode = event.target.value
    this.layout.removeTokens()
    if (!this.layout.isPicture() && this.drawingBeforePicture) return this.takeDrawingBack(before)
    if (this.layout.isPicture() && !this.layout.picture) this.layout.picture = defaultPicture(this.grid)
    if (this.pictureFollowsGrid() && (await this.changeGridSize(this.grid.columns, before))) return

    this.render()
    this.keepChange(before)
  }

  // Back to Draw (Anthony's report of 5 December: the grid stayed the one of the picture): the grid and the drawing as
  // they were before the picture, what was laid on the picture kept where it holds, in the same step. Remembered while
  // the editor stays open (Anthony's decision), kept after an undo: the map may go on the picture and back again
  takeDrawingBack(before) {
    const { columns, rows } = this.drawingBeforePicture
    this.layout.takeDrawingBack(this.drawingBeforePicture, new SquareGrid(columns, rows))
    this.useGridSize({ columns, rows })
    this.render()
    this.keepChange(before)
  }

  // On a map played on a picture whose proportions are known, the grid follows the picture (Anthony's request): the
  // rows follow its proportions, the picture covers the whole grid, the number of cells across is all one chooses
  pictureFollowsGrid() {
    return this.layout.isPicture() && Boolean(this.pictureRatio)
  }

  // The switch of the bar, the panel and the tools of the drawing follow the way the map is made (after an undo too)
  showMaking() {
    const isPicture = this.layout.isPicture()
    this.makingChoiceTargets.forEach((choice) => { choice.checked = choice.value === this.layout.mode })
    this.drawingPanelTarget.hidden = isPicture
    this.picturePanelTarget.hidden = !isPicture
    this.drawingToolsTargets.forEach((tools) => tools.toggleAttribute("data-picture", isPicture))
    // On a picture only the blocked zones paint: no brush without them
    this.brushButtonTarget.hidden = isPicture && !this.toolTargets.some((button) => button.dataset.toolKind === "blocker")
    this.showBoardCursor()
    this.showPictureSettings()
  }

  showPictureSettings() {
    const picture = this.layout.picture
    if (!picture) return

    this.pictureSliderTargets.forEach((slider) => {
      const { bounds, toSlider } = sliders[slider.dataset.setting]
      const [lowest, highest] = bounds(this.grid)
      Object.assign(slider, { min: lowest, max: highest })
      slider.value = toSlider(picture[slider.dataset.setting])
    })
    this.showCellPixels()
  }

  // "Une case fait environ 71 px de l'image.": the measure the makers of battle maps give (70 px per cell)
  showCellPixels() {
    if (!this.hasCellPixelsTarget) return

    const pixels = this.pictureWidthInPixels && Math.round(this.pictureWidthInPixels / this.grid.columns)
    this.cellPixelsTarget.hidden = !pixels
    if (pixels) this.cellPixelsTarget.textContent = this.cellPixelsTarget.dataset.template.replace("%{pixels}", pixels)
  }

  // A setting moved: drawn at once, kept as one step of the history once let go (keepPictureSetting)
  changePictureSetting(event) {
    this.pictureBefore ??= this.layout.snapshot()
    const slider = event.target
    this.layout.picture = { ...this.layout.picture,
                            [slider.dataset.setting]: sliders[slider.dataset.setting].fromSlider(Number(slider.value)) }
    this.render()
  }

  keepPictureSetting() {
    if (!this.pictureBefore) return

    this.keepChange(this.pictureBefore)
    this.pictureBefore = null
    this.showPictureSettings()
  }

  // Asked first in the window of the app (Anthony's request), though Undo brings it all back
  async clearEverything() {
    if (this.layout.isEmpty()) return
    if (!(await confirmWithDialog(this.clearQuestionValue, this.clearButtonTarget))) return

    const before = this.layout.snapshot()
    this.layout.clear()
    this.render()
    this.keepChange(before)
  }

  addColumn() {
    this.columnsInputTarget.value = this.grid.columns + 1
    this.resizeGrid()
  }

  removeColumn() {
    this.columnsInputTarget.value = this.grid.columns - 1
    this.resizeGrid()
  }

  resizeGrid() {
    this.changeGridSize(Number.parseInt(this.columnsInputTarget.value, 10))
  }

  // The columns given, the rows following the proportions, both within the bounds of a grid. A drawing stays in the
  // middle: the grid grows, or shrinks, on every side, and something that would go out is asked first. On a picture,
  // the grid grows from its top left corner and the picture with it, over the whole grid: nothing asked (Anthony's
  // request: the picture is never cut), what goes out (tokens, painted zones, the drawing kept for Draw) is taken out
  // all the same, Undo brings it back. before: the state the step starts from (choosing to play on a picture lays the
  // grid in the same step). Whether the grid was changed
  async changeGridSize(typedColumns, before = this.layout.snapshot()) {
    const { columns, rows } = this.sizeFor(typedColumns)
    const pictureToFit = this.pictureFollowsGrid() && !isFitted(this.layout.picture, columns)
    if (columns === this.grid.columns && rows === this.grid.rows && !pictureToFit) {
      this.showSize()
      return false
    }
    const shift = this.pictureFollowsGrid() ? [0, 0] : this.layout.shiftFor(columns, rows)
    const asksFirst = !this.pictureFollowsGrid() && this.layout.hasSomethingOutside(columns, rows, shift)
    if (asksFirst && !(await confirmWithDialog(this.shrinkQuestionValue, this.columnsInputTarget))) {
      this.showSize()
      return false
    }
    this.layout.moveBy(shift)
    this.layout.cropTo(new SquareGrid(columns, rows))
    if (this.pictureFollowsGrid()) this.layout.picture = fittedPicture(this.layout.picture, columns)
    this.useGridSize({ columns, rows })
    this.render()
    this.keepChange(before)
    return true
  }

  sizeFor(typedColumns) {
    const followsPicture = this.pictureFollowsGrid()
    return gridSizeFor(typedColumns, { currentColumns: this.grid.columns, followsPicture,
                                       ratio: followsPicture ? this.pictureRatio : this.gridRatio })
  }

  // A new grid (resized, or given back by undo): the whole map shown again
  useGridSize({ columns, rows }) {
    if (columns !== this.grid.columns || rows !== this.grid.rows) {
      this.grid = new SquareGrid(columns, rows)
      this.layout.grid = this.grid
      this.navigation.view = new BoardView(this.grid)
      this.resizeView()
    }
    this.showSize()
  }

  showSize() {
    this.columnsInputTarget.value = this.grid.columns
    this.rowsCountTarget.textContent = this.grid.rows
    this.showCellPixels()
  }

  // Ctrl or Cmd + Z undoes, with Shift (or Ctrl + Y) redoes. Not while typing: a field undoes its own text
  undoWithKeys(event) {
    if (!(event.ctrlKey || event.metaKey) || isTyping(event) || this.keysBelongToThePage()) return

    const key = event.key.toLowerCase()
    if (key !== "z" && key !== "y") return

    event.preventDefault()
    if (key === "y" || event.shiftKey) this.redo()
    else this.undo()
  }

  showHistory() {
    this.undoButtonTarget.disabled = !this.history.canUndo()
    this.redoButtonTarget.disabled = !this.history.canRedo()
    this.clearButtonTarget.disabled = this.layout.isEmpty()
  }

  hidePointer() {
    this.isPointerOverBoard = false
    this.pointerCell = null
    this.pointerMarksTarget.replaceChildren()
  }

  // What the first finger painted before the second one came stays (and is saved)
  startPinch() {
    if (this.press?.moved) this.keepChange(this.press.before)
    this.press = null
    this.finishStroke()
    this.hidePointer()
    this.navigation.startPinch(this.activePointers)
  }

  render() {
    if (this.layout.isPicture()) {
      renderPicture(this.drawingTarget, { grid: this.grid, url: this.pictureUrlValue, picture: this.layout.picture,
                                          ground: this.pictureGround ?? undefined,
                                          ratio: this.pictureRatio })
    } else {
      renderMap(this.drawingTarget, { grid: this.grid, floors: this.layout.floors, edges: this.layout.edges,
                                      objects: this.layout.objects })
    }
    if (this.tool.kind === "blocker" && !this.layout.isPicture()) {
      renderNaturalBlocks(this.drawingTarget, this.grid, naturalBlocks({ grid: this.grid, floors: this.layout.floors,
                                                                          edges: this.layout.edges }))
    }
    renderBlockedCells(this.drawingTarget, this.layout.blocked)
    renderEvents(this.drawingTarget, this.layout.events)
    renderTokens(this.drawingTarget, this.layout.tokens, this.tokenCharactersValue)
    showPlacedCharacters(this.toolTargets, this.layout.tokens)
    this.showMaking()
    this.showFigures()
    this.showBoardCursor()
  }

  // The direction of the next object put, a quarter turn more each time (the button of the bar, or R)
  rotatePlacement() {
    this.placementRotation = (this.placementRotation + 1) % 4
    this.showRotation()
  }

  rotateWithKey(event) {
    if (isTyping(event) || event.ctrlKey || event.metaKey || event.altKey || this.keysBelongToThePage()) return

    this.rotatePlacement()
  }

  showRotation() {
    this.rotationLabelTarget.title = this.rotationLabelValue.replace("__degrees__", this.placementRotation * 90)
  }

  // Delete or Backspace take away the token or the object under the pointer, or the wall of a side close to it
  // (Stimulus knows neither as a key filter of an action: checked here)
  deleteWithKey(event) {
    if (!deletingKeys.includes(event.key)) return
    if (this.carried && !isTyping(event)) return this.throwCarriedObjectAway(event)
    if (!this.isPointerOverBoard || !this.lastPoint || isTyping(event) || this.press) return

    event.preventDefault()
    this.deleteAt(this.lastPoint)
  }

  deleteAt(point) {
    const side = this.grid.nearestSide(point)
    const before = this.layout.snapshot()
    const isDeleted = this.layout.removeTokenAt(side.column, side.row) ||
      this.layout.removeEventAt(side.column, side.row) ||
      this.layout.removeObjectAt(side.column, side.row) ||
      (side.distance < deletingReach && this.layout.removeEdge(side))
    if (!isDeleted) return

    this.render()
    this.keepChange(before)
  }

  // « 120 cases · 14 murs · 3 portes », in the plural rules of the language of the page
  // Not for a map played on a picture: they count the drawing, kept aside
  showFigures() {
    this.figuresTarget.hidden = this.layout.isPicture()
    const doorCount = [...this.layout.edges.values()].filter((edgeKey) => edgeKey === doorKey).length
    const counts = { cells: this.layout.floors.size, walls: this.layout.edges.size - doorCount, doors: doorCount,
                     objects: this.layout.objects.length }
    const pluralRules = new Intl.PluralRules(document.documentElement.lang || "en")
    this.figuresTarget.textContent = Object.entries(counts).map(([figure, count]) => {
      const labels = this.figureLabelsValue[figure]
      return (labels[pluralRules.select(count)] ?? labels.other).replace("%{count}", count)
    }).join(" · ")
  }

  applyTool(event) {
    const side = this.grid.nearestSide(this.boardPoint(event))
    if (!this.grid.inside(side.column, side.row)) return

    const isFirstCell = !this.stroke.hasApplied
    this.stroke.hasApplied = true
    if (!this.changeLayout(side, isFirstCell)) return

    this.stroke.changed = true
    this.render()
  }

  // The tool in hand changes the map (map_tools): what it changes, how, is its own
  changeLayout(side, isFirstCell) {
    return mapToolOf(this.tool.kind).apply(side, this.toolContext(), isFirstCell)
  }

  // What the tools read and change (map_tools/index.js)
  toolContext() {
    return { layout: this.layout, grid: this.grid, tool: this.tool, stroke: this.stroke ?? {},
             brushSize: this.brushSize, rotation: this.placementRotation, tokenCharacters: this.tokenCharactersValue,
             copyCreature: (creatureKey, column, row) => this.copyCreature(creatureKey, column, row) }
  }

  // One copy at a time. The copy joins the list of the table; the creature of the bestiary stays the tool, each token
  // put being a creature of its own (decision of Anthony, 5 December)
  async copyCreature(creatureKey, column, row) {
    if (this.isCopying) return

    this.isCopying = true
    const body = new FormData()
    body.append("key", creatureKey)
    const response = await fetch(this.creatureUrlValue, { method: "POST", body, headers: jsonHeaders() })
      .catch(() => null)
    this.isCopying = false
    if (!response?.ok) {
      this.statusTarget.textContent = this.copyFailedMessageValue
      return
    }
    const character = await response.json()
    this.tokenCharactersValue = { ...this.tokenCharactersValue, [character.id]: { name: character.name, kind: character.kind } }
    this.addTableToken(character)
    const before = this.layout.snapshot()
    if (!this.layout.placeToken(character.id, column, row)) return

    this.render()
    this.keepChange(before)
  }

  // Its line in the list of the table, in both panels, made from the template of the page
  addTableToken({ id, name }) {
    this.tableTokensTargets.forEach((list, index) => {
      const line = this.tokenTemplateTargets[index].content.firstElementChild.cloneNode(true)
      line.dataset.searchName = name.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase()
      line.querySelectorAll("[data-tool-key]").forEach((element) => { element.dataset.toolKey = id })
      line.querySelector("[data-token-name]").textContent = name
      const swatch = line.querySelector("svg")
      swatch.dataset.toolName = name
      drawToolSwatch(swatch, this.tokenCharactersValue)
      list.append(line)
    })
    this.tableTokensEmptyTargets.forEach((empty) => { empty.hidden = true })
  }

  // Where the tool would act, shown by the tool itself (map_tools): its cells, or its side for a wall
  markPointer(event) {
    this.hidePointer()
    this.followCellUnderPointer(event)
    if (this.pointerOnlyMovesTheMap()) return

    this.isPointerOverBoard = true
    const side = this.grid.nearestSide(this.lastPoint)
    if (!this.grid.inside(side.column, side.row) || this.tool === noTool) return

    mapToolOf(this.tool.kind).mark(side, this.toolContext(), pointerMarks(this.pointerMarksTarget, this.grid))
  }

  // The point of the map under the pointer (BoardNavigation#pointAt)
  boardPoint(event) {
    return this.navigation.pointAt(event)
  }

  // One save at a time, so that an older drawing never arrives last: a stroke made meanwhile is sent once it is back
  async save() {
    // The editor of the home page has no map to save to: its drawing lives in the page only
    if (!this.urlValue) return
    if (this.isSaving) {
      this.hasUnsavedStroke = true
      return
    }
    this.isSaving = true
    this.hasUnsavedStroke = false
    this.showSaveState(this.savingLabelValue)
    const isSaved = await this.request().then((response) => response.ok, () => false)
    this.isSaving = false
    this.statusTarget.textContent = isSaved ? "" : this.saveFailedMessageValue
    this.showSaveState(isSaved ? this.savedLabelValue.replace("__time__", currentTime()) : "")
    if (this.hasUnsavedStroke) this.save()
  }

  // « Enregistrement… », then « Enregistré à 14:32 », kept through a refresh by morphing (renaming)
  showSaveState(text) {
    this.lastSaveState = text
    this.saveStateTarget.textContent = text
  }

  // keepalive: the last stroke is still saved when the page is left right after it, when the map is small enough
  request() {
    const layout = JSON.stringify(this.layout.toJSON())
    const body = new FormData()
    body.append("layout", layout)
    body.append("columns", this.grid.columns)
    body.append("rows", this.grid.rows)
    return fetch(this.urlValue, {
      method: "PATCH",
      body,
      keepalive: fitsKeepalive(layout),
      headers: jsonHeaders()
    })
  }
}

const jsonHeaders = () => (
  { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content, Accept: "application/json" }
)

// Hours and minutes in the language of the page
const currentTime = () => (
  new Intl.DateTimeFormat(document.documentElement.lang || "en", { hour: "2-digit", minute: "2-digit" })
    .format(new Date())
)

const isSameTool = (first, second) => first.kind === second.kind && first.key === second.key

const toolOf = (button) => ({ kind: button.dataset.toolKind, key: button.dataset.toolKey })
