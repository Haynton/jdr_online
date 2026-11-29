import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import SquareGrid from "map_editor/square_grid"
import MapLayout from "map_editor/map_layout"
import DrawingHistory from "map_editor/drawing_history"
import { pointerMarks } from "map_editor/pointer_marks"
import { createSvgElement } from "map_editor/svg"
import { drawToolSwatch } from "map_editor/tool_swatches"
import { isTyping } from "map_editor/typing"
import { mapToolOf, worksOnPicture } from "map_tools"
import { showFloatingMessage } from "floating_messages"
import { confirmWithDialog } from "confirm_dialog"
import { tokensForEditing, charactersOfTokens, tokenChanges, withoutTokens } from "map_editor/play_tokens"

// The map of the board in the game room, beside its zoom (board_zoom_controller.js) and its tokens
// (room_board_controller.js), on the frame of the room.
// For every page of the table: a new drawing of the map of the board, sent when the game master changes it
// (game_rooms/_board_layout, BoardLayoutSender), is drawn again in place, the view of each kept, and what stops a
// token follows (the blocked cells and sides read by the moves).
// For the game master (decisions of 29 November):
// - a click on a trap of the board opens its menu, shown or hidden from the players, like in the map editor (under
//   the menu of the token standing on it, if there is one), saved at once;
// - « Éditeur de carte » of the bar opens the map editor of the room (game_rooms/_map_editor): the tools of the map
//   editor (map_tools), over the board; the room gives way (data-editing-map). The drawing changes in this page only,
//   undone and redone like in the editor, and is saved at « Terminer », when the players see it all at once; when the
//   page is left with changes, they are saved too. « Annuler » drops them, asked first. While it is open, the board
//   has data-map-tool: a click acts with the tool instead of opening the menu of a token. The hand, Space and the
//   middle button still move the map (decision: the hand stays a switch of the board). Its tab « Mise en scène » puts
//   and takes away the tokens in play (map_editor/play_tokens.js: the board hides its own while the editor draws them)
//   and the traps, saved at « Terminer » too
const mainButton = 0
const clickTolerance = 5
const noTool = { kind: "none" }
const toolsLeftByClickingAgain = ["eraser", "remover", "blocker"]

export default class extends Controller {
  static targets = ["map", "layout", "editor", "tool", "swatch", "undoButton", "redoButton", "rotationLabel",
                    "brushButton", "handButton", "state", "finishButton", "eventMenu", "eventMenuTitle", "eventChoice",
                    "saveFailedMessage", "eventFailedMessage", "noBoardMessage", "copyFailedMessage", "scene",
                    "tableTokens", "tableTokensEmpty", "tokenTemplate"]
  static values = { layoutUrl: String, eventUrl: String, eventLabels: Object }

  // Before connect: Stimulus calls the callbacks of the targets already in the page first (toolTargetConnected)
  initialize() {
    this.tool = noTool
    this.brushSize = 1
    this.placementRotation = 0
  }

  // A drawing sent by the server: drawn at once, except while the game master changes the map (it is drawn when the
  // editor closes)
  layoutTargetConnected(element) {
    if (!this.hasMapTarget || element.dataset.gameMapId !== this.mapTarget.dataset.gameMapId) return

    this.mapTarget.dataset.blockedCells = element.dataset.blockedCells
    this.mapTarget.dataset.blockedSides = element.dataset.blockedSides
    if (this.editing) return
    if (this.mapTarget.dataset.mapPreviewLayoutValue !== element.dataset.layout) {
      this.mapTarget.dataset.mapPreviewLayoutValue = element.dataset.layout
    }
  }

  // Another map on the board, or none: the editor closes, its changes with it (they belonged to the other map)
  mapTargetDisconnected() {
    this.closeEventMenu()
    if (this.editing) this.leave()
  }

  swatchTargetConnected(swatch) {
    drawToolSwatch(swatch, this.tokenCharacters ?? this.sceneCharacters())
  }

  // The panel loaded (lazy): who the characters of the tokens are, also for the drawing being edited
  sceneTargetConnected() {
    this.tokenCharacters = { ...this.sceneCharacters(), ...this.tokenCharacters }
    if (this.editing) this.mapTarget.dataset.mapPreviewTokenCharactersValue = JSON.stringify(this.tokenCharacters)
  }

  sceneCharacters() {
    return this.hasSceneTarget ? JSON.parse(this.sceneTarget.dataset.tokenCharacters) : {}
  }

  toolTargetConnected() {
    this.pressCurrentTool()
  }

  // The editor -------------------------------------------------------------------------------------------------------

  open() {
    if (!this.hasMapTarget || !this.hasEditorTarget) return showFloatingMessage(this.noBoardMessageTarget)

    this.closeEventMenu()
    this.reloadPanelOfAnotherMap()
    this.grid = new SquareGrid(Number(this.mapTarget.dataset.mapPreviewColumnsValue),
                               Number(this.mapTarget.dataset.mapPreviewRowsValue))
    this.layoutAtOpening = this.mapTarget.dataset.mapPreviewLayoutValue
    this.boardTokensAtOpening = this.boardTokens()
    this.layout = new MapLayout({ ...JSON.parse(this.layoutAtOpening),
                                  tokens: tokensForEditing(this.boardTokensAtOpening) }, this.grid)
    this.drawingAtOpening = JSON.stringify(this.layout.toJSON())
    this.tokenCharacters = { ...this.sceneCharacters(), ...charactersOfTokens(this.boardTokensAtOpening) }
    this.mapTarget.dataset.mapPreviewTokenCharactersValue = JSON.stringify(this.tokenCharacters)
    this.showBoardTokens(false)
    this.drawLayout()
    this.history = new DrawingHistory()
    this.editing = true
    this.useTool(noTool)
    this.element.setAttribute("data-editing-map", "")
    this.element.setAttribute("data-map-tool", "")
    this.editorTarget.toggleAttribute("data-picture", this.layout.isPicture())
    this.editorTarget.hidden = false
    this.showHistory()
    this.showBrushSize()
    this.showRotation()
    this.showHand()
    // The panels close, a creature in hand is put down: the board is free
    this.dispatch("opened")
  }

  async finish() {
    if (!this.hasChanges()) return this.leave()

    this.finishButtonTarget.disabled = true
    const response = await this.save().catch(() => null)
    this.finishButtonTarget.disabled = false
    if (!response?.ok) return showFloatingMessage(this.saveFailedMessageTarget)

    // Saved: the drawing stays as it is (the server sends it back to every page), the tokens in play come back in
    // the answer
    Turbo.renderStreamMessage(await response.text())
    this.leave({ keepDrawing: true })
  }

  async cancel(event) {
    const button = event.currentTarget
    if (this.hasChanges() && !(await confirmWithDialog(button.dataset.confirmQuestion, button))) return

    this.leave()
  }

  // The map as the server has it comes back (the last drawing it sent, or the one of the opening), unless it was just
  // saved
  leave({ keepDrawing = false } = {}) {
    this.editing = false
    this.clearMarks()
    this.element.removeAttribute("data-editing-map")
    this.element.removeAttribute("data-map-tool")
    if (this.hasEditorTarget) this.editorTarget.hidden = true
    if (!this.hasMapTarget) return

    this.showBoardTokens(true)
    if (keepDrawing) {
      this.mapTarget.dataset.mapPreviewLayoutValue = JSON.stringify(withoutTokens(this.layout.toJSON()))
      return
    }
    const sent = this.sentLayout()
    this.mapTarget.dataset.mapPreviewLayoutValue = sent?.dataset.layout ?? this.layoutAtOpening
  }

  // Changes not saved yet, when the page is left: saved (keepalive), the players see them
  saveWhenLeaving() {
    if (this.editing && this.hasChanges()) this.save()
  }

  // Compared with the drawing as it was opened, written the same way (MapLayout#toJSON)
  hasChanges() {
    return this.editing && JSON.stringify(this.layout.toJSON()) !== this.drawingAtOpening
  }

  save() {
    const body = new FormData()
    body.append("layout", JSON.stringify(withoutTokens(this.layout.toJSON())))
    body.append("tokens", JSON.stringify(tokenChanges(this.boardTokensAtOpening, this.layout.tokens)))
    return fetch(this.layoutUrlValue, {
      method: "PATCH", body, keepalive: true,
      headers: { ...requestHeaders(), Accept: "text/vnd.turbo-stream.html" }
    })
  }

  // The tokens in play of the page of the game master (game_rooms/_board_tokens)
  boardTokens() {
    const element = this.element.querySelector("[data-room-board-target=tokens]")
    return element ? JSON.parse(element.dataset.tokens) : []
  }

  // The board draws the tokens in play, except while the editor draws them
  showBoardTokens(shown) {
    const layer = this.mapTarget.querySelector("[data-board-tokens-layer]")
    if (layer) layer.style.display = shown ? "" : "none"
  }

  // The panel was loaded for another map, put on the board since: loaded again
  reloadPanelOfAnotherMap() {
    if (!this.hasSceneTarget || this.sceneTarget.dataset.gameMapId === this.mapTarget.dataset.gameMapId) return

    document.getElementById("room-map-editor-build")?.reload()
  }

  sentLayout() {
    return this.layoutTargets.find((element) => element.dataset.gameMapId === this.mapTarget.dataset.gameMapId)
  }

  // The tools ---------------------------------------------------------------------------------------------------------

  // A tool that only takes away, clicked again, is put down
  chooseTool(event) {
    const button = event.currentTarget
    const chosen = { kind: button.dataset.toolKind, key: button.dataset.toolKey }
    const isSame = chosen.kind === this.tool.kind && chosen.key === this.tool.key
    this.useTool(isSame && toolsLeftByClickingAgain.includes(chosen.kind) ? noTool : chosen)
  }

  useTool(tool) {
    this.tool = tool
    this.clearMarks()
    this.pressCurrentTool()
  }

  pressCurrentTool() {
    this.toolTargets.forEach((button) => {
      const isCurrent = button.dataset.toolKind === this.tool.kind && button.dataset.toolKey === this.tool.key
      button.setAttribute("aria-pressed", String(isCurrent))
    })
  }

  // Escape closes the menu of a trap, or puts the tool down
  dropWithKeys() {
    this.closeEventMenu()
    if (!this.editing || document.querySelector("dialog[open]")) return

    this.useTool(noTool)
  }

  dropWithRightClick(event) {
    if (!this.editing) return

    event.preventDefault()
    this.useTool(noTool)
  }

  nextBrushSize(event) {
    const sizes = JSON.parse(event.currentTarget.dataset.brushSizes)
    this.brushSize = sizes[(sizes.indexOf(this.brushSize) + 1) % sizes.length]
    this.showBrushSize()
  }

  showBrushSize() {
    const button = this.brushButtonTarget
    const label = button.dataset.brushLabel.replaceAll("__size__", this.brushSize)
    button.querySelector("[data-brush-mark]").textContent = this.brushSize
    button.querySelector("[data-brush-label]").textContent = label
    button.setAttribute("aria-label", label)
    button.title = button.dataset.brushHint.replaceAll("__size__", this.brushSize)
  }

  rotatePlacement() {
    this.placementRotation = (this.placementRotation + 1) % 4
    this.showRotation()
  }

  showRotation() {
    const button = this.rotationLabelTarget
    button.title = button.dataset.rotationLabel.replace("__degrees__", this.placementRotation * 90)
  }

  // The hand and the zoom of the board, in the bar of tools of the room and in the bar of the editor (Anthony's
  // requests: like in the map editor), held by the controller of the board (board_zoom_controller.js)
  toggleHand() {
    this.boardZoom()?.toggleHand()
    this.showHand()
  }

  // Every button of the hand (the bar of the room, the bar of the editor), also when H toggles it
  // (board-zoom:hand)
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

  // Ctrl or Cmd + Z (with Shift, or Y, to redo), R to turn, never while typing
  useKeys(event) {
    if (!this.editing || isTyping(event) || document.querySelector("dialog[open]")) return

    const key = event.key.toLowerCase()
    if ((event.ctrlKey || event.metaKey) && (key === "z" || key === "y")) {
      event.preventDefault()
      return key === "y" || event.shiftKey ? this.redo() : this.undo()
    }
    if (key === "r" && !event.ctrlKey && !event.metaKey && !event.altKey) this.rotatePlacement()
  }

  undo() {
    this.goBackTo(this.history.undo(this.layout.snapshot()))
  }

  redo() {
    this.goBackTo(this.history.redo(this.layout.snapshot()))
  }

  goBackTo(snapshot) {
    if (!snapshot) return

    this.layout.restore(snapshot)
    this.drawLayout()
    this.showHistory()
  }

  showHistory() {
    this.undoButtonTarget.disabled = !this.history.canUndo()
    this.redoButtonTarget.disabled = !this.history.canRedo()
    const state = this.stateTarget
    state.textContent = this.hasChanges() ? state.dataset.pending : state.dataset.hint
  }

  // The strokes -------------------------------------------------------------------------------------------------------

  startStroke(event) {
    if (!this.editing || event.button !== mainButton || this.tool === noTool || this.movesTheMap()) return
    if (this.layout.isPicture() && !worksOnPicture(this.tool.kind)) return

    event.preventDefault()
    this.stroke = { changed: false, removing: null, hasApplied: false, before: this.layout.snapshot() }
    this.applyTool(event)
  }

  continueStroke(event) {
    if (!this.editing) return

    if (this.stroke) this.applyTool(event)
    this.markPointer(event)
  }

  endStroke() {
    if (!this.stroke) return

    if (this.stroke.changed) this.history.record(this.stroke.before)
    this.stroke = null
    this.showHistory()
  }

  applyTool(event) {
    const side = this.sideAt(event)
    if (!side) return

    const isFirstCell = !this.stroke.hasApplied
    this.stroke.hasApplied = true
    if (!mapToolOf(this.tool.kind).apply(side, this.toolContext(), isFirstCell)) return

    this.stroke.changed = true
    this.drawLayout()
  }

  drawLayout() {
    this.mapTarget.dataset.mapPreviewLayoutValue = JSON.stringify(this.layout.toJSON())
  }

  // Where the tool would act, shown by the tool itself (map_tools), in a group of the board above the drawing
  markPointer(event) {
    this.clearMarks()
    const side = this.sideAt(event)
    if (!side || this.tool === noTool || this.movesTheMap()) return
    if (this.layout.isPicture() && !worksOnPicture(this.tool.kind)) return

    const group = createSvgElement("g", { "data-map-tool-marks": "", "pointer-events": "none" }, this.mapTarget)
    mapToolOf(this.tool.kind).mark(side, this.toolContext(), pointerMarks(group, this.grid))
  }

  clearMarks() {
    if (this.hasMapTarget) this.mapTarget.querySelector("[data-map-tool-marks]")?.remove()
  }

  movesTheMap() {
    return Boolean(this.mapTarget.closest("[data-moving-map]"))
  }

  // What the tools read and change (map_tools/index.js)
  toolContext() {
    return { layout: this.layout, grid: this.grid, tool: this.tool, stroke: this.stroke ?? {},
             brushSize: this.brushSize, rotation: this.placementRotation, tokenCharacters: this.tokenCharacters ?? {},
             copyCreature: (creatureKey, column, row) => this.copyCreature(creatureKey, column, row) }
  }

  // A creature of the bestiary, copied into the table by the server at its first token (like in the map editor): its
  // copy joins the enemies of the panel and becomes the tool, its token is put. One copy at a time
  async copyCreature(creatureKey, column, row) {
    if (this.isCopying || !this.hasSceneTarget) return

    this.isCopying = true
    const body = new FormData()
    body.append("key", creatureKey)
    const response = await fetch(this.sceneTarget.dataset.creatureUrl, {
      method: "POST", body, headers: { ...requestHeaders(), Accept: "application/json" }
    }).catch(() => null)
    this.isCopying = false
    if (!response?.ok) return showFloatingMessage(this.copyFailedMessageTarget)

    const character = await response.json()
    this.tokenCharacters = { ...this.tokenCharacters, [character.id]: { name: character.name, kind: character.kind } }
    this.mapTarget.dataset.mapPreviewTokenCharactersValue = JSON.stringify(this.tokenCharacters)
    this.addTableToken(character)
    this.useTool({ kind: "token", key: String(character.id) })
    const before = this.layout.snapshot()
    if (!this.layout.placeToken(character.id, column, row)) return

    this.history.record(before)
    this.drawLayout()
    this.showHistory()
  }

  // Its line among the enemies of the table, made from the template of the panel
  addTableToken({ id, name }) {
    if (!this.hasTokenTemplateTarget) return

    const line = this.tokenTemplateTarget.content.firstElementChild.cloneNode(true)
    line.dataset.searchName = name.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase()
    line.querySelectorAll("[data-tool-key]").forEach((element) => { element.dataset.toolKey = id })
    line.querySelector("[data-token-name]").textContent = name
    line.querySelector("svg").dataset.toolName = name
    this.tableTokensTarget.append(line)
    this.tableTokensEmptyTargets.forEach((empty) => { empty.hidden = true })
  }

  // The side of the cell under the pointer, through the view of the board (map_editor/board_navigation.js); nothing
  // outside the grid
  sideAt(event) {
    const navigation = this.boardNavigation()
    if (!navigation) return null

    const grid = this.grid ?? this.boardGrid()
    const side = grid.nearestSide(navigation.pointAt(event))
    return grid.inside(side.column, side.row) ? side : null
  }

  boardNavigation() {
    return this.boardZoom()?.navigation
  }

  boardZoom() {
    const board = this.hasMapTarget && this.mapTarget.closest("[data-controller~='board-zoom']")
    return board ? this.application.getControllerForElementAndIdentifier(board, "board-zoom") : null
  }

  boardGrid() {
    const { mapPreviewColumnsValue: columns, mapPreviewRowsValue: rows } = this.mapTarget.dataset
    return new SquareGrid(Number(columns), Number(rows))
  }

  // The menu of a trap -------------------------------------------------------------------------------------------------

  // A plain click on a trap of the board, outside the editor: its menu (room_board_controller.js opens the one of a
  // token standing on it first, this one comes under it)
  clickBoard(event) {
    if (this.editing || this.movesTheMap() || this.wasDragged(event)) return

    const side = this.sideAt(event)
    const layout = JSON.parse(this.mapTarget.dataset.mapPreviewLayoutValue)
    const trap = side && (layout.events ?? []).find((placed) => placed.column === side.column && placed.row === side.row)
    if (!trap || !(trap.key in this.eventLabelsValue)) return this.closeEventMenu()

    this.menuEvent = trap
    this.eventMenuTitleTarget.textContent = this.eventLabelsValue[trap.key]
    this.eventChoiceTargets.forEach((choice) => {
      choice.setAttribute("aria-checked", String((choice.dataset.hidden === "true") === (trap.hidden !== false)))
    })
    this.eventMenuTarget.hidden = false
    this.placeEventMenu(event)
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

function requestHeaders() {
  return { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content }
}
