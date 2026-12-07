import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import SquareGrid from "map_editor/square_grid"
import MapLayout from "map_editor/map_layout"
import DrawingHistory from "map_editor/drawing_history"
import { pointerMarks } from "map_editor/pointer_marks"
import { showPlacedCharacters } from "map_editor/placed_characters"
import CarriedObject from "map_editor/carried_object"
import { createSvgElement } from "map_editor/svg"
import { drawToolSwatch } from "map_editor/tool_swatches"
import { isTyping } from "map_editor/typing"
import { boardZoomOf } from "map_editor/board_zoom_of"
import { mapToolOf, worksOnPicture } from "map_tools"
import { showFloatingMessage } from "floating_messages"
import { confirmWithDialog } from "confirm_dialog"
import { tokensForEditing, charactersOfTokens, tokenChanges, withoutTokens } from "map_editor/play_tokens"
import { rememberCellsInPlay, followMoves, withCellsInPlay } from "map_editor/followed_moves"
import { gridSizeFor } from "map_editor/grid_size"
import { fitsKeepalive } from "map_editor/save_body"
import { defaultPicture, fittedPicture, isFitted, sliders } from "map_editor/picture_settings"
import { tableLanguageHeaders } from "table_language"

// The map editor of the game room, for the game master (decisions of 29 November: the tools of the map editor in the
// game), on the frame of the room, beside the zoom (board_zoom_controller.js), the tokens (room_board_controller.js) and
// the map outside the editor (room_map_tools_controller.js). « Éditeur de carte » of the bar opens it
// (game_rooms/_map_editor): the tools of the map editor (map_tools), over the board; the room gives way
// (data-editing-map). The drawing changes in this page only, undone and redone like in the editor, and is saved at
// « Terminer », when the players see it all at once; when the page is left with changes, they are saved too.
// « Annuler » drops them, asked first. While it is open, the board has data-map-tool: a click acts with the tool
// instead of opening the menu of a token. The hand, Space and the middle button still move the map.
// Its tab « Mise en scène » puts and takes away the tokens in play (map_editor/play_tokens.js: the board hides its own
// while the editor draws them) and the traps; with no tool in hand, a token is dragged to another cell, and a click on
// a token or a trap opens the menu of its cell, shown or hidden from the players (Anthony's request: like the map
// editor). Its bar also changes the way the map is made (drawn or on a picture) and the size of its grid, and its tab
// « Construire » the picture (Anthony's requests), shown here at once; at « Terminer », the board is then drawn again
// on every page
const mainButton = 0
const clickTolerance = 5
const noTool = { kind: "none" }
const toolsLeftByClickingAgain = ["eraser", "remover", "blocker", "side_blocker"]
const menuRoom = 8
const smallestFittingScreen = 768

export default class extends Controller {
  static targets = ["map", "layout", "editor", "tool", "swatch", "undoButton", "redoButton", "rotationLabel",
                    "brushButton", "state", "finishButton", "saveFailedMessage", "createFailedMessage",
                    "copyFailedMessage", "scene", "tableTokens", "tableTokensEmpty", "tokenTemplate", "makingChoice",
                    "columnsInput", "rowsCount", "pictureInput", "picturePending", "cellPixels", "pictureSlider",
                    "cellMenu", "cellChoice", "pictureTypeMessage", "pictureSizeMessage", "boardTokens",
                    "panelToggle"]
  static values = { layoutUrl: String, boardMapUrl: String, eventLabels: Object }

  // Before connect: Stimulus calls the callbacks of the targets already in the page first (toolTargetConnected)
  initialize() {
    this.pressedPointers = new Set()
    this.tool = noTool
    this.brushSize = 1
    this.placementRotation = 0
  }

  // The new map drawn for an empty board has come (createMapOnTheBoard): the editor opens on it, once the map has
  // drawn itself
  mapTargetConnected() {
    if (!this.openingOnNewMap) return

    this.openingOnNewMap = false
    requestAnimationFrame(() => this.open())
  }

  // The tokens in play sent again by the server (a player moved a pawn, game_rooms/_board_tokens): while the editor is
  // open, the pawns the game master left where they were follow (map_editor/followed_moves.js); not in the middle of
  // a stroke or a drag, but once it ends
  boardTokensTargetConnected() {
    if (!this.editing) return

    this.movesWaiting = true
    if (!this.stroke && !this.press) this.followMovesInPlay()
  }

  followMovesInPlay() {
    if (!this.movesWaiting || !this.editing) return

    this.movesWaiting = false
    const boardTokens = this.boardTokens()
    rememberCellsInPlay(this.cellsInPlay, boardTokens)
    this.layout.tokens = followMoves(this.layout.tokens, boardTokens, this.cellsInPlay)
    this.boardTokensAtOpening = withCellsInPlay(this.boardTokensAtOpening, boardTokens)
    const atOpening = JSON.parse(this.drawingAtOpening)
    atOpening.tokens = followMoves(atOpening.tokens ?? [], boardTokens, this.cellsInPlay)
    this.drawingAtOpening = JSON.stringify(atOpening)
    this.drawLayout()
    this.showHistory()
  }

  // Another map on the board, or none: the editor closes, its changes with it (they belonged to the other map)
  mapTargetDisconnected() {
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

  // A line of the panel arrives after the opening when the panel of another map is loaded again: marked at once
  toolTargetConnected(button) {
    this.pressCurrentTool()
    if (this.editing) showPlacedCharacters([button], this.layout.tokens)
  }

  // Opening and closing ---------------------------------------------------------------------------------------------

  open() {
    if (!this.hasEditorTarget || this.editing) return
    if (!this.hasMapTarget) return this.createMapOnTheBoard()

    this.reloadPanelOfAnotherMap()
    this.readTheBoard()
    this.takeTheTokensInPlay()
    this.fitBlankMapToScreen()
    this.drawLayout()
    this.history = new DrawingHistory()
    this.editing = true
    this.useTool(noTool)
    this.showTheEditor()
    // The panels close, a creature in hand is put down, the menu of a trap closes: the board is free
    this.dispatch("opened")
  }

  // No map on the board (Anthony's request: draw one in the middle of the game): the server draws a new empty map for
  // the table and puts it on the board; the editor opens when it arrives (mapTargetConnected)
  async createMapOnTheBoard() {
    if (this.openingOnNewMap) return

    this.openingOnNewMap = true
    const response = await fetch(this.boardMapUrlValue, {
      method: "POST", headers: { ...requestHeaders(), Accept: "text/vnd.turbo-stream.html" }
    }).catch(() => null)
    if (response?.ok) return Turbo.renderStreamMessage(await response.text())

    this.openingOnNewMap = false
    showFloatingMessage(this.createFailedMessageTarget)
  }

  // The map as the board shows it: its grid, its picture, its drawing
  readTheBoard() {
    this.grid = new SquareGrid(Number(this.mapTarget.dataset.mapPreviewColumnsValue),
                               Number(this.mapTarget.dataset.mapPreviewRowsValue))
    this.sizeAtOpening = { columns: this.grid.columns, rows: this.grid.rows }
    this.gridRatio = this.grid.rows / this.grid.columns
    this.pictureUrlAtOpening = this.mapTarget.dataset.mapPreviewPictureUrlValue ?? ""
    this.pictureFile = null
    this.readPictureProportions(this.pictureUrlAtOpening)
    this.layoutAtOpening = this.mapTarget.dataset.mapPreviewLayoutValue
  }

  // A new map, still empty and hidden from the players, takes the shape of the screen (Anthony's request, like the map
  // editor of « Mes cartes »): its cells across kept, its rows following the proportions of the board. Never a step to
  // undo, nor a change to give up; sent at « Terminer » with the rest. Not on a narrow screen (a phone in portrait
  // would make it a tall strip)
  fitBlankMapToScreen() {
    if (!this.hiddenFromPlayers() || this.layout.isPicture() || !this.layout.isEmpty()) return
    if (window.innerWidth < smallestFittingScreen) return

    const board = this.mapTarget.parentElement
    this.gridRatio = board.clientHeight / board.clientWidth
    this.useGridSize(gridSizeFor(this.grid.columns, { currentColumns: this.grid.columns, ratio: this.gridRatio }))
    // Not a change of the game master: « Annuler » asks nothing for it
    this.sizeAtOpening = { columns: this.grid.columns, rows: this.grid.rows }
  }

  // A new map drawn here stays hidden from the players until « Terminer » (BoardMapsController#create)
  hiddenFromPlayers() {
    return this.mapTarget.dataset.hiddenFromPlayers === "true"
  }

  // The tokens in play in the drawing being edited, the board hiding its own meanwhile
  takeTheTokensInPlay() {
    this.boardTokensAtOpening = this.boardTokens()
    this.cellsInPlay = new Map()
    rememberCellsInPlay(this.cellsInPlay, this.boardTokensAtOpening)
    this.layout = new MapLayout({ ...JSON.parse(this.layoutAtOpening),
                                  tokens: tokensForEditing(this.boardTokensAtOpening) }, this.grid)
    this.drawingAtOpening = JSON.stringify(this.layout.toJSON())
    const sceneCharacters = this.sceneCharacters()
    this.tokenCharacters = { ...sceneCharacters, ...charactersOfTokens(this.boardTokensAtOpening) }
    this.mapTarget.dataset.mapPreviewTokenCharactersValue = JSON.stringify(this.tokenCharacters)
    this.showBoardTokens(false)
  }

  // The room gives way to the editor (data-editing-map), a click acts with the tool (data-map-tool)
  showTheEditor() {
    this.element.setAttribute("data-editing-map", "")
    this.element.setAttribute("data-map-tool", "")
    this.mapTarget.dataset.mapPreviewGroundDotsValue = "true"
    this.editorTarget.hidden = false
    this.showMaking()
    this.showHistory()
    this.showBrushSize()
    this.showRotation()
  }

  // A map still hidden from the players is saved even unchanged: « Terminer » is what shows it to them
  async finish() {
    this.putCarriedObjectBack()
    if (!this.hasChanges() && !this.hiddenFromPlayers()) return this.leave()

    this.finishButtonTarget.disabled = true
    const response = await this.save().catch(() => null)
    this.finishButtonTarget.disabled = false
    if (!response?.ok) return showFloatingMessage(this.saveFailedMessageTarget)

    // Saved: the drawing stays as it is (the server sends it back to every page), the tokens in play (or the whole
    // board) come back in the answer
    Turbo.renderStreamMessage(await response.text())
    this.leave({ keepDrawing: true })
  }

  // On a new map still hidden from the players, the map goes too: the board is empty again, like before the editor
  // opened (Anthony's decision)
  async cancel(event) {
    const button = event.currentTarget
    if (this.hasChanges() && !(await confirmWithDialog(button.dataset.confirmQuestion, button))) return

    const newMap = this.hiddenFromPlayers()
    this.leave()
    if (newMap) this.takeTheNewMapAway()
  }

  // The server takes it off the board and deletes it (BoardMapsController#destroy); the empty board comes back
  async takeTheNewMapAway() {
    const response = await fetch(this.boardMapUrlValue, {
      method: "DELETE", headers: { ...requestHeaders(), Accept: "text/vnd.turbo-stream.html" }
    }).catch(() => null)
    if (response?.ok) Turbo.renderStreamMessage(await response.text())
  }

  // The map as the server has it comes back (the last drawing it sent, or the one of the opening), unless it was just
  // saved
  leave({ keepDrawing = false } = {}) {
    this.editing = false
    this.carried = null
    this.drawingBeforePicture = null
    // A finger still down on the map would otherwise write its drag on the board, the editor closed
    this.press = null
    this.stroke = null
    this.refreshIfHeld()
    this.clearMarks()
    this.closeCellMenu()
    this.closePanel()
    this.element.removeAttribute("data-editing-map")
    this.element.removeAttribute("data-map-tool")
    if (this.hasEditorTarget) this.editorTarget.hidden = true
    this.pointerCell = null
    if (!this.hasMapTarget) return

    this.mapTarget.style.cursor = ""

    // The dots of the empty ground help to paint, not to play
    this.mapTarget.dataset.mapPreviewGroundDotsValue = "false"
    this.showBoardTokens(true)
    if (keepDrawing) {
      this.mapTarget.dataset.mapPreviewLayoutValue = JSON.stringify(withoutTokens(this.layout.toJSON()))
      return this.forgetPictureFile()
    }
    this.showGridOnBoard(this.sizeAtOpening)
    this.mapTarget.dataset.mapPreviewPictureUrlValue = this.pictureUrlAtOpening
    this.forgetPictureFile()
    const sent = this.sentLayout()
    this.mapTarget.dataset.mapPreviewLayoutValue = sent?.dataset.layout ?? this.layoutAtOpening
  }

  // A refresh of the room sent by the server while the map is being edited (a level given, the creation of the table
  // finished: broadcast_refresh_to) would replace the page: the editor closed and its changes lost (found on 30
  // November). It waits: refused here, and asked again once the editor closes, with what was saved
  holdRefreshWhileEditing(event) {
    if (!this.editing || new URL(event.detail.url, window.location.href).href !== window.location.href) return

    event.preventDefault()
    this.refreshHeld = true
  }

  refreshIfHeld() {
    if (!this.refreshHeld) return

    this.refreshHeld = false
    Turbo.visit(window.location.href, { action: "replace" })
  }

  // Changes not saved yet, when the page is left: saved (keepalive), the players see them
  saveWhenLeaving() {
    if (this.editing && this.hasChanges()) this.save()
  }

  // Changes that cannot leave with the page (keepalive holds 64 KB at most: a picture, a large map): the browser asks
  warnBeforeLeaving(event) {
    if (!this.hasChanges() || this.leavesWithThePage()) return

    event.preventDefault()
    event.returnValue = ""
  }

  leavesWithThePage({ layout, tokens } = this.drawingToSave()) {
    return !this.pictureFile && fitsKeepalive(layout, tokens)
  }

  drawingToSave() {
    return { layout: JSON.stringify(withoutTokens(this.layout.toJSON())),
             tokens: JSON.stringify(tokenChanges(this.boardTokensAtOpening, this.layout.tokens)) }
  }

  // Compared with the drawing as it was opened, written the same way (MapLayout#toJSON)
  hasChanges() {
    if (!this.editing) return false

    const resized = this.grid.columns !== this.sizeAtOpening.columns || this.grid.rows !== this.sizeAtOpening.rows
    return resized || Boolean(this.pictureFile) || JSON.stringify(this.layout.toJSON()) !== this.drawingAtOpening
  }

  save() {
    const { layout, tokens } = this.drawingToSave()
    const body = new FormData()
    body.append("layout", layout)
    body.append("tokens", tokens)
    body.append("columns", this.grid.columns)
    body.append("rows", this.grid.rows)
    if (this.pictureFile) body.append("picture", this.pictureFile)
    return fetch(this.layoutUrlValue, {
      method: "PATCH", body, keepalive: this.leavesWithThePage({ layout, tokens }),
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

  // On a phone, the panel is a drawer over the bottom of the map (RoomMapToolsHelper::BUILD_PANEL_CLASSES)
  togglePanel() {
    this.showPanel(!this.editorTarget.hasAttribute("data-panel-open"))
  }

  closePanel() {
    this.showPanel(false)
  }

  showPanel(open) {
    if (!this.hasEditorTarget) return

    this.editorTarget.toggleAttribute("data-panel-open", open)
    this.panelToggleTargets.forEach((button) => button.setAttribute("aria-expanded", open))
  }

  useTool(tool) {
    this.closePanel()
    this.putCarriedObjectBack()
    this.tool = tool
    this.clearMarks()
    this.closeCellMenu()
    this.pressCurrentTool()
    this.showDraggableCursor()
  }

  pressCurrentTool() {
    this.toolTargets.forEach((button) => {
      const isCurrent = button.dataset.toolKind === this.tool.kind && button.dataset.toolKey === this.tool.key
      button.setAttribute("aria-pressed", String(isCurrent))
    })
  }

  // Escape closes the menu of a cell, or puts the tool down
  dropWithKeys() {
    if (!this.editing || this.press || document.querySelector("dialog[open]")) return
    if (this.cellMenuCell) return this.closeCellMenu()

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

    this.closeCellMenu()
    this.useGridSize(this.layout.restore(snapshot))
    // A pawn a player moved meanwhile stays where it is in play: the undo gives back the game master's changes only
    this.layout.tokens = followMoves(this.layout.tokens, this.boardTokens(), this.cellsInPlay)
    this.drawLayout()
    this.showMaking()
    this.showHistory()
  }

  showHistory() {
    this.undoButtonTarget.disabled = !this.history.canUndo()
    this.redoButtonTarget.disabled = !this.history.canRedo()
    const state = this.stateTarget
    state.textContent = this.hasChanges() ? state.dataset.pending : state.dataset.hint
  }

  // A change made outside a stroke (the way, the grid, the picture, a token moved, a menu): drawn, undone like a
  // stroke
  keepChange(before) {
    this.history.record(before)
    this.drawLayout()
    this.showMaking()
    this.showHistory()
  }

  // The way and the grid --------------------------------------------------------------------------------------------

  // Drawn or on a picture: the drawing is kept either way, the tokens are taken off, those in play too (decision of
  // Anthony, 2 December: a token could be left beyond the walls), all undone like a stroke. On a picture, the grid is
  // laid over it in the same step
  async chooseMaking(event) {
    const before = this.layout.snapshot()
    const leavesTheDrawing = event.target.value === "picture" && !this.layout.isPicture()
    if (leavesTheDrawing) this.drawingBeforePicture = this.layout.keptDrawing()
    this.layout.mode = event.target.value
    this.layout.removeTokens()
    if (!this.layout.isPicture() && this.drawingBeforePicture) return this.takeDrawingBack(before)
    if (this.layout.isPicture() && !this.layout.picture) this.layout.picture = defaultPicture(this.grid)
    if (this.pictureFollowsGrid() && (await this.changeGridSize(this.grid.columns, before))) return

    this.keepChange(before)
  }

  // Back to Draw (Anthony's report of 5 December: the grid stayed the one of the picture): the grid and the drawing as
  // they were before the picture, what was laid on the picture kept where it holds, in the same step. Remembered while
  // the editor stays open (Anthony's decision), kept after an undo: the map may go on the picture and back again
  takeDrawingBack(before) {
    const { columns, rows } = this.drawingBeforePicture
    this.layout.takeDrawingBack(this.drawingBeforePicture, new SquareGrid(columns, rows))
    this.useGridSize({ columns, rows })
    this.keepChange(before)
  }

  // The radios, the panel and the tools of the drawing follow the way the map is made (after an undo too). On a
  // picture, a tool of the drawing in hand is put down: its panel gives way, it would do nothing, and the tokens could
  // no longer be dragged (Anthony's report)
  showMaking() {
    if (!this.toolActsHere() && this.tool !== noTool) this.useTool(noTool)
    this.makingChoiceTargets.forEach((choice) => { choice.checked = choice.value === this.layout.mode })
    this.editorTarget.toggleAttribute("data-picture", this.layout.isPicture())
    this.showSize()
    this.showPictureSettings()
  }

  // On a picture whose proportions are known, the grid follows it (its rows, the picture over the whole grid)
  pictureFollowsGrid() {
    return this.layout.isPicture() && Boolean(this.pictureRatio)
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

  // Like the map editor: the drawing stays in the middle (on a picture, the grid grows from its top left corner); what
  // would go out, tokens in play included, is asked first (Anthony's decision), then taken out. Whether it changed
  async changeGridSize(typedColumns, before = this.layout.snapshot()) {
    const followsPicture = this.pictureFollowsGrid()
    const { columns, rows } = gridSizeFor(typedColumns, { currentColumns: this.grid.columns, followsPicture,
                                                          ratio: followsPicture ? this.pictureRatio : this.gridRatio })
    const pictureToFit = followsPicture && !isFitted(this.layout.picture, columns)
    if (columns === this.grid.columns && rows === this.grid.rows && !pictureToFit) return this.showSize()

    const shift = followsPicture ? [0, 0] : this.layout.shiftFor(columns, rows)
    const input = this.columnsInputTarget
    if (this.layout.hasSomethingOutside(columns, rows, shift) &&
        !(await confirmWithDialog(input.dataset.confirmQuestion, input))) return this.showSize()

    this.layout.moveBy(shift)
    this.layout.cropTo(new SquareGrid(columns, rows))
    if (followsPicture) this.layout.picture = fittedPicture(this.layout.picture, columns)
    this.useGridSize({ columns, rows })
    this.keepChange(before)
    return true
  }

  // A new grid (resized, or given back by undo): the board and its view follow
  useGridSize({ columns, rows }) {
    if (columns !== this.grid.columns || rows !== this.grid.rows) {
      this.grid = new SquareGrid(columns, rows)
      this.layout.grid = this.grid
      this.showGridOnBoard({ columns, rows })
    }
    this.showSize()
  }

  showGridOnBoard({ columns, rows }) {
    Object.assign(this.mapTarget.dataset, { mapPreviewColumnsValue: columns, mapPreviewRowsValue: rows })
    const board = this.mapTarget.closest("[data-controller~='board-zoom']")
    if (board) Object.assign(board.dataset, { boardZoomColumnsValue: columns, boardZoomRowsValue: rows })
  }

  showSize() {
    if (!this.hasColumnsInputTarget || !this.grid) return

    this.columnsInputTarget.value = this.grid.columns
    this.rowsCountTarget.textContent = this.grid.rows
    this.showCellPixels()
  }

  // The picture ------------------------------------------------------------------------------------------------------

  // Chosen or dropped on its frame (image_drop_controller.js puts a dropped file in the field)
  choosePicture(event) {
    const [file] = event.target.files
    if (file) this.usePicture(file)
  }

  // Shown at once over the grid, which follows it; sent at « Terminer ». Checked first like the server does
  // (GameMap::IMAGE_CONTENT_TYPES, IMAGE_MAX_SIZE): refused, the bubble says why
  usePicture(file) {
    const refusal = pictureRefusal(file, this.pictureInputTarget.dataset)
    if (refusal) return showFloatingMessage(this[`${refusal}MessageTarget`])

    this.forgetPictureFile()
    this.pictureFile = file
    this.pictureObjectUrl = URL.createObjectURL(file)
    this.picturePendingTarget.hidden = false
    this.readPictureProportions(this.pictureObjectUrl, () => this.layPicture())
  }

  async layPicture() {
    const before = this.layout.snapshot()
    this.layout.mode = "picture"
    this.layout.picture ??= defaultPicture(this.grid)
    this.mapTarget.dataset.mapPreviewPictureUrlValue = this.pictureObjectUrl
    if (await this.changeGridSize(this.grid.columns, before)) return

    this.keepChange(before)
  }

  forgetPictureFile() {
    if (this.pictureObjectUrl) URL.revokeObjectURL(this.pictureObjectUrl)
    this.pictureObjectUrl = null
    this.pictureFile = null
    if (this.hasPicturePendingTarget) this.picturePendingTarget.hidden = true
  }

  // Its proportions and its width, known once it is loaded
  readPictureProportions(url, whenLoaded = () => this.showPictureSettings()) {
    this.pictureRatio = null
    this.pictureWidthInPixels = null
    if (!url) return

    const picture = new Image()
    picture.addEventListener("load", () => {
      this.pictureRatio = picture.naturalHeight / picture.naturalWidth
      this.pictureWidthInPixels = picture.naturalWidth
      whenLoaded()
    })
    picture.src = url
  }

  showPictureSettings() {
    const picture = this.layout?.picture
    if (!picture) return

    this.pictureSliderTargets.forEach((slider) => {
      const { bounds, toSlider } = sliders[slider.dataset.setting]
      const [lowest, highest] = bounds(this.grid)
      Object.assign(slider, { min: lowest, max: highest })
      slider.value = toSlider(picture[slider.dataset.setting])
    })
    this.showCellPixels()
  }

  showCellPixels() {
    if (!this.hasCellPixelsTarget) return

    const pixels = this.pictureWidthInPixels && Math.round(this.pictureWidthInPixels / this.grid.columns)
    this.cellPixelsTarget.hidden = !pixels
    if (pixels) this.cellPixelsTarget.textContent = this.cellPixelsTarget.dataset.template.replace("%{pixels}", pixels)
  }

  // A setting moved: drawn at once, one step of the history once let go
  changePictureSetting(event) {
    this.pictureBefore ??= this.layout.snapshot()
    const slider = event.target
    this.layout.picture = { ...this.layout.picture,
                            [slider.dataset.setting]: sliders[slider.dataset.setting].fromSlider(Number(slider.value)) }
    this.drawLayout()
  }

  keepPictureSetting() {
    if (!this.pictureBefore) return

    this.keepChange(this.pictureBefore)
    this.pictureBefore = null
  }

  // The strokes -------------------------------------------------------------------------------------------------------

  // With no tool in hand, a press on a token, a trap or an object: it is dragged; a click on a token or a trap opens the
  // menu of its cell. A second finger is a pinch of the board (board_zoom_controller.js): the stroke or the drag stops
  // there
  startStroke(event) {
    this.pressedPointers.add(event.pointerId)
    if (this.pressedPointers.size > 1) return this.stopForPinch()
    if (!this.editing || event.button !== mainButton || this.movesTheMap()) return
    if (!this.toolActsHere()) return this.pressCell(event)

    event.preventDefault()
    this.stroke = { changed: false, removing: null, hasApplied: false, before: this.layout.snapshot() }
    this.applyTool(event)
    if (this.carried && this.stroke.changed) this.putCarriedObjectDown()
  }

  continueStroke(event) {
    if (!this.editing || this.pressedPointers.size > 1) return
    this.followCellUnderPointer(event)
    if (this.press) return this.dragCellContent(event)

    if (this.stroke) this.applyTool(event)
    this.markPointer(event)
  }

  endStroke(event) {
    this.pressedPointers.delete(event.pointerId)
    if (this.press) this.releaseCell(event)
    else if (this.stroke) this.endTheStroke()
    if (this.editing) this.followCellUnderPointer(event)
    this.followMovesInPlay()
  }

  endTheStroke() {
    if (this.stroke.changed) this.history.record(this.stroke.before)
    this.stroke = null
    this.showHistory()
  }

  // What the first finger did before the second one came stays (and can be undone); a press does not open a menu
  stopForPinch() {
    this.clearMarks()
    if (this.press?.moved) this.keepChange(this.press.before)
    this.press = null
    if (this.stroke?.changed) this.history.record(this.stroke.before)
    this.stroke = null
    if (this.history) this.showHistory()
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
    showPlacedCharacters(this.toolTargets, this.layout.tokens)
    this.showDraggableCursor()
  }

  // Where the tool would act, shown by the tool itself (map_tools), in a group of the board above the drawing
  markPointer(event) {
    this.clearMarks()
    const side = this.sideAt(event)
    if (!side || !this.toolActsHere() || this.movesTheMap()) return

    const group = createSvgElement("g", { "data-map-tool-marks": "", "pointer-events": "none" }, this.mapTarget)
    mapToolOf(this.tool.kind).mark(side, this.toolContext(), pointerMarks(group, this.grid))
  }

  clearMarks() {
    if (this.hasMapTarget) this.mapTarget.querySelector("[data-map-tool-marks]")?.remove()
  }

  // A tool in hand that acts on this map: none on a map played on a picture for the tools of the drawing
  toolActsHere() {
    return this.tool !== noTool && !(this.layout.isPicture() && !worksOnPicture(this.tool.kind))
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

  // The tokens and traps put ------------------------------------------------------------------------------------------

  // Anthony's request: the traps move too; Julien's: the objects too
  pressCell(event) {
    const side = this.sideAt(event)
    const content = side && this.layout.draggableAt(side.column, side.row)
    if (!content) return this.closeCellMenu()

    event.preventDefault()
    if (content.kind === "object") return this.takeObjectInHand(side, event)
    this.press = { ...content, cell: [side.column, side.row], start: [content.dragged.column, content.dragged.row],
                   at: [event.clientX, event.clientY], before: this.layout.snapshot(), moved: false }
  }

  // One click on an object put takes it back in hand, as the tool of its kind (map_editor/carried_object.js)
  takeObjectInHand(side, event) {
    const carried = CarriedObject.takeAt(this.layout, side.column, side.row)
    this.useTool(carried.tool)
    this.carried = carried
    this.rotationBeforeCarrying = this.placementRotation
    this.placementRotation = carried.rotation
    this.showRotation()
    this.drawLayout()
    this.markPointer(event)
  }

  // Put where the click was: one step of the history with its taking, then the tool is put down
  putCarriedObjectDown() {
    this.stroke.before = this.carried.before
    this.endTheStroke()
    this.forgetCarriedObject()
    this.useTool(noTool)
  }

  // Put down anywhere else, it goes back where it was
  putCarriedObjectBack() {
    if (!this.carried) return

    this.carried.putBack(this.layout)
    this.forgetCarriedObject()
    this.drawLayout()
  }

  forgetCarriedObject() {
    this.carried = null
    this.placementRotation = this.rotationBeforeCarrying
    this.showRotation()
  }

  // From the cell it was taken by: a large object keeps its grip
  dragCellContent(event) {
    const { dragged, cell, start, at } = this.press
    if (Math.hypot(event.clientX - at[0], event.clientY - at[1]) <= clickTolerance) return

    const side = this.sideAt(event)
    if (!side) return
    const column = start[0] + side.column - cell[0]
    const row = start[1] + side.row - cell[1]
    if ((column === dragged.column && row === dragged.row) || !this.layout.mayMove(this.press, column, row)) return

    Object.assign(dragged, { column, row })
    this.press.moved = true
    this.closeCellMenu()
    this.drawLayout()
  }

  // Read again when the cursor is shown, so that Undo under a still pointer shows at once
  followCellUnderPointer(event) {
    const side = this.sideAt(event)
    this.pointerCell = side && [side.column, side.row]
    this.showDraggableCursor()
  }

  forgetCellUnderPointer() {
    this.pointerCell = null
    this.showDraggableCursor()
  }

  // Written on the map, above the cursors of the board (game_rooms/_board): only while something can be dragged. Also
  // when the hand or the space bar turns on (board-zoom:hand), the pointer still
  showDraggableCursor() {
    if (!this.editing || !this.hasMapTarget) return

    // A press that drags nothing (the middle button moving the map) leaves the board its own cursors
    const isPressingElsewhere = this.pressedPointers.size > 0 && !this.press
    const isOverDraggable = !isPressingElsewhere && Boolean(this.pointerCell) && !this.toolActsHere() &&
      !this.movesTheMap() && Boolean(this.layout.draggableAt(...this.pointerCell))
    this.mapTarget.style.cursor = this.press?.moved ? "grabbing" : (isOverDraggable ? "grab" : "")
  }

  // The menu belongs to the tokens and the traps only
  releaseCell(event) {
    const { cell, moved, before, kind } = this.press
    this.press = null
    if (moved) return this.keepChange(before)
    if (kind === "object") return this.closeCellMenu()

    this.openCellMenu(cell, event)
  }

  // The menu of a cell: its token, then its trap (a token standing on a trap shows both), each shown or hidden from
  // the players (game_rooms/_map_editor_cell_menu)
  openCellMenu([column, row], event) {
    this.cellMenuCell = [column, row]
    const token = this.layout.tokenAt(column, row)
    const mapEvent = this.layout.eventAt(column, row)
    const titles = { token: token && (this.tokenCharacters?.[token.character_id]?.name ?? ""),
                     event: mapEvent && (this.eventLabelsValue[mapEvent.key] ?? "") }
    const menu = this.cellMenuTarget
    menu.querySelectorAll("[data-menu-part]").forEach((part) => {
      part.hidden = titles[part.dataset.menuPart] == null
      part.querySelector("[data-menu-title]").textContent = titles[part.dataset.menuPart] ?? ""
    })
    menu.querySelector("[data-menu-separator]").hidden = !(token && mapEvent)
    this.cellChoiceTargets.forEach((choice) => {
      const hidden = choice.dataset.kind === "token" ? token?.hidden !== false : this.layout.eventHidden(column, row)
      choice.setAttribute("aria-checked", String((choice.dataset.hidden === "true") === hidden))
    })
    menu.hidden = false
    this.placeCellMenu(event)
  }

  // Once shown: a hidden element has no offsetParent, and the box it is placed in is not the same on a phone (the pile
  // of the editor) and from 768 px (the room)
  placeCellMenu(event) {
    const menu = this.cellMenuTarget
    const room = (menu.offsetParent ?? this.element).getBoundingClientRect()
    const menuWidth = menu.offsetWidth || 256
    const left = Math.min(event.clientX - room.left + menuRoom, room.width - menuWidth - menuRoom)
    menu.style.left = `${Math.max(menuRoom, left)}px`
    menu.style.top = `${event.clientY - room.top}px`
  }

  chooseCellState(event) {
    if (!this.cellMenuCell) return

    const [column, row] = this.cellMenuCell
    const before = this.layout.snapshot()
    const hidden = event.currentTarget.dataset.hidden === "true"
    const changed = event.currentTarget.dataset.kind === "event" ? this.layout.hideEvent(column, row, hidden)
      : this.hideToken(column, row, hidden)
    this.closeCellMenu()
    if (changed) this.keepChange(before)
  }

  // A token in play: hidden from the players, or shown (saved at « Terminer »)
  hideToken(column, row, hidden) {
    const token = this.layout.tokenAt(column, row)
    if (!token || (token.hidden !== false) === hidden) return false

    token.hidden = hidden
    return true
  }

  closeCellMenu() {
    this.cellMenuCell = null
    if (this.hasCellMenuTarget) this.cellMenuTarget.hidden = true
  }

  // A creature of the bestiary, copied into the table by the server at each token put (like in the map editor): its
  // copy joins the enemies of the panel, its token is put, the creature of the bestiary stays the tool. One copy at a
  // time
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
    const before = this.layout.snapshot()
    if (this.layout.placeToken(character.id, column, row)) this.keepChange(before)
  }

  // Its line among the enemies of the table, made from the template of the panel
  addTableToken({ id, name }) {
    if (!this.hasTokenTemplateTarget) return

    const line = this.tokenTemplateTarget.content.firstElementChild.cloneNode(true)
    line.dataset.searchName = name.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase()
    line.querySelectorAll("[data-tool-key]").forEach((element) => { element.dataset.toolKey = id })
    line.querySelector("[data-token-name]").textContent = name
    line.querySelector("svg").dataset.toolName = name
    this.tableTokensTarget.append(line)
    this.tableTokensEmptyTargets.forEach((empty) => { empty.hidden = true })
  }

  // The side of the cell under the pointer, through the view of the board (map_editor/board_navigation.js); nothing
  // outside the grid
  sideAt(event) {
    const navigation = boardZoomOf(this.application, this.mapTarget)?.navigation
    if (!navigation || !this.grid) return null

    const side = this.grid.nearestSide(navigation.pointAt(event))
    return this.grid.inside(side.column, side.row) ? side : null
  }
}

// "pictureType" or "pictureSize" when the server would refuse the file, nothing otherwise. accepted: the types,
// maxSize: the bytes (the data of the field of the picture)
const pictureRefusal = (file, { accepted, maxSize }) => {
  if (!accepted.split(",").includes(file.type)) return "pictureType"
  if (file.size > Number(maxSize)) return "pictureSize"
  return null
}

const requestHeaders = () => (
  { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content, ...tableLanguageHeaders() }
)
