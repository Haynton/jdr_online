import { Controller } from "@hotwired/stimulus"
import SquareGrid, { cellSize, sideKey } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { renderBoardTokens } from "map_editor/token_renderer"
import { naturalBlocks } from "map_editor/passage"
import { passageOf, walkTowards, reachableCells, sameCell } from "map_editor/board_moves"
import { renderReachVeil } from "map_editor/reach_renderer"
import { renderEvents } from "map_editor/event_renderer"
import { floatDamage } from "map_editor/damage_float"
import { cellUnderCentre, heldCorner, placeTokenAt, motionReduced, fadeIn, leaveGhostAtStart } from "map_editor/token_drag"
import BoardView from "map_editor/board_view"
import BoardNavigation from "map_editor/board_navigation"

const clickMovementTolerance = 5
const snapDuration = 100
const goblinsWarningDelay = 900
const chatLinesKept = 3
const pauseBeforeTheReach = 300
const pauseBeforeTheWalk = 500
// Slower than a token moved by another player in the game room: the eye has the time to follow her
const openingStepDuration = 260

// The board of the home page: a real map drawn twice (map_preview_controller.js), the game master's side under the
// players' one, split by the hinge. The moves are those of the game room (token_drag.js, board_moves.js), nothing is sent
export default class extends Controller {
  static targets = ["scene", "gameMasterMap", "playersMap", "split", "chat", "moveBubble"]
  static values = { tokens: Array, blockedCells: Array, layout: Object, columns: Number, rows: Number,
                    cellLength: Number, messages: Object, trap: Object,
                    openingWalk: Array }

  connect() {
    this.tokens = this.tokensValue.map((token) => ({ ...token }))
    this.grid = new SquareGrid(this.columnsValue, this.rowsValue)
    this.walls = this.wallsOfTheMap()
    this.layers = new Map(this.maps().map((map) => [map, createSvgElement("g", { "data-board-tokens-layer": "" }, map)]))
    this.navigation = new BoardNavigation(this.gameMasterMapTarget, new BoardView(this.grid))
    this.pointers = new Map()
    this.fitToBoard()
    this.drawTokens()
    this.moveHinge()
    this.resizeObserver = new ResizeObserver(() => this.fitToBoard())
    this.resizeObserver.observe(this.sceneTarget)
    this.watchForTheOpeningWalk()
  }

  disconnect() {
    this.resizeObserver.disconnect()
    this.stopTheOpeningWalk()
    clearTimeout(this.goblinsWarning)
  }

  // Once, when the board is in view and the tablet at its full size: a hero walks her way to the trap, her reach shown,
  // as on a player's turn
  watchForTheOpeningWalk() {
    if (motionReduced()) return

    this.viewObserver = new IntersectionObserver(([entry]) => {
      this.boardSeen = entry.isIntersecting
      this.startTheOpeningWalk()
    }, { threshold: 0.6 })
    this.viewObserver.observe(this.sceneTarget)
  }

  // Also on grow-on-scroll:grown, sent by the section of the tablet (grow_on_scroll_controller.js)
  startTheOpeningWalk() {
    if (this.openingWalkPlayed || !this.boardSeen || !this.element.closest("[data-grown]")) return

    this.openingWalkPlayed = true
    this.viewObserver.disconnect()
    this.walkToTheTrap()
  }

  async walkToTheTrap() {
    const way = this.openingWalkValue
    const walk = { walker: this.tokens.find((token) => sameCell([token.column, token.row], way[0])), timers: [] }
    this.openingWalk = walk
    if (!await this.waitDuringTheWalk(walk, pauseBeforeTheReach)) return

    const reach = this.reachOf(walk.walker)
    this.maps().forEach((map) => fadeIn(renderReachVeil(map, reach, [this.columnsValue, this.rowsValue])))
    if (!await this.waitDuringTheWalk(walk, pauseBeforeTheWalk)) return

    for (const cell of way.slice(1)) {
      if (!await this.stepTo(walk, cell)) return
    }
    this.openingWalk = null
    this.removeReachVeils()
    this.tellTheMoveOf(walk.walker, reach.get(way.at(-1).join(",")), way)
  }

  // One cell, slid on both sides; the token stands there once it has arrived, where a touch would stop it
  async stepTo(walk, [column, row]) {
    this.maps().forEach((map) => {
      const tokenGroup = this.tokenGroupOf(walk.walker, map)
      if (!tokenGroup) return

      tokenGroup.getBoundingClientRect()
      tokenGroup.style.transition = `transform ${openingStepDuration}ms linear`
      placeTokenAt(tokenGroup, walk.walker, [column * cellSize, row * cellSize])
    })
    const arrived = await this.waitDuringTheWalk(walk, openingStepDuration)
    Object.assign(walk.walker, { column, row })
    this.clearTransforms(walk.walker)
    this.drawTokens()
    return arrived
  }

  // Resolves false once the walk was stopped: the rest of it is not played
  waitDuringTheWalk(walk, duration) {
    return new Promise((resolve) => {
      walk.timers.push(setTimeout(() => resolve(this.openingWalk === walk), duration))
    })
  }

  // Any touch on the board: the visitor plays, the walk stops where it is
  stopTheOpeningWalk() {
    this.openingWalkPlayed = true
    this.viewObserver?.disconnect()
    const walk = this.openingWalk
    if (!walk) return

    this.openingWalk = null
    walk.timers.forEach((timer) => clearTimeout(timer))
    this.removeReachVeils()
    this.clearTransforms(walk.walker)
    this.drawTokens()
  }

  removeReachVeils() {
    this.maps().forEach((map) => map.querySelector("[data-reach-veil]")?.remove())
  }

  trapCell() {
    return [this.trapValue.column, this.trapValue.row]
  }

  maps() {
    return [this.gameMasterMapTarget, this.playersMapTarget]
  }

  wallsOfTheMap() {
    const { emptyCells, sides } = naturalBlocks({ grid: this.grid, floors: new Map(Object.entries(this.layoutValue.floors)),
                                                  edges: new Map(Object.entries(this.layoutValue.edges)) })
    const blockedSides = sides.map(({ column, row, sideIndex }) => {
      return sideKey([column, row], this.grid.neighbours(column, row)[sideIndex])
    })
    const blockedCells = this.blockedCellsValue.map((key) => key.split(",").map(Number))
    return { cells: [...emptyCells, ...blockedCells], sides: blockedSides }
  }

  drawTokens() {
    renderBoardTokens(this.layers.get(this.gameMasterMapTarget), this.tokens)
    renderBoardTokens(this.layers.get(this.playersMapTarget), this.tokens.filter((token) => !token.hidden))
  }

  moveHinge() {
    this.sceneTarget.style.setProperty("--split", `${this.splitTarget.value}%`)
  }

  // The knob of the hinge, dragged: the range under it keeps the value, and the keyboard
  pressHinge(event) {
    event.preventDefault()
    event.currentTarget.setPointerCapture(event.pointerId)
    this.hingeDragged = true
  }

  dragHinge(event) {
    if (!this.hingeDragged) return

    const scene = this.sceneTarget.getBoundingClientRect()
    const share = ((event.clientX - scene.left) / scene.width) * 100
    this.splitTarget.value = Math.min(Math.max(share, Number(this.splitTarget.min)), Number(this.splitTarget.max))
    this.moveHinge()
  }

  releaseHinge() {
    this.hingeDragged = false
  }

  // The two sides show the same part of the map: the view of the zoom is read on one, copied on the other
  fitToBoard() {
    const { width, height } = this.sceneTarget.getBoundingClientRect()
    if (!width || !height) return

    this.navigation.resize(width, height, { top: 0, right: 0, bottom: 0, left: 0 })
    this.showView()
  }

  showView() {
    this.playersMapTarget.setAttribute("viewBox", this.gameMasterMapTarget.getAttribute("viewBox"))
  }

  zoomIn() {
    this.navigation.zoomIn()
    this.showView()
  }

  zoomOut() {
    this.navigation.zoomOut()
    this.showView()
  }

  showWholeMap() {
    this.navigation.showWholeMap()
    this.showView()
  }

  // A pinch of a touchpad (ctrlKey) zooms; the wheel alone scrolls the page
  zoomWithWheel(event) {
    if (!event.ctrlKey) return

    this.navigation.wheel(event)
    this.showView()
  }

  startGesture(event) {
    this.navigation.startGesture(event)
  }

  zoomWithGesture(event) {
    this.navigation.gesture(event)
    this.showView()
  }

  // On a token, its drag; elsewhere the map moves; two fingers zoom
  press(event) {
    this.stopTheOpeningWalk()
    const map = event.currentTarget
    this.pointers.set(event.pointerId, [event.clientX, event.clientY])
    map.setPointerCapture(event.pointerId)
    if (this.pointers.size === 2) return this.startPinch()

    event.preventDefault()
    const token = this.tokenUnder(event, map)
    if (token && this.mayMove(token, map)) return this.pressToken(event, map, token)

    this.navigation.startMoving(event)
  }

  drag(event) {
    if (!this.pointers.has(event.pointerId)) return

    this.pointers.set(event.pointerId, [event.clientX, event.clientY])
    if (this.navigation.isPinching()) return this.pinch()
    if (this.tokenDrag) return this.dragToken(event)
    if (!this.navigation.isMoving()) return

    this.navigation.move(event)
    this.showView()
  }

  release(event) {
    this.pointers.delete(event.pointerId)
    if (this.pointers.size < 2) this.navigation.stopPinch()
    this.navigation.stopMoving()
    if (this.tokenDrag?.pointerId === event.pointerId) this.dropToken()
  }

  startPinch() {
    this.cancelTokenDrag()
    this.navigation.startPinch(this.pointers)
  }

  pinch() {
    this.navigation.pinch(this.pointers)
    this.showView()
  }

  pressToken(event, map, token) {
    const [pointerX, pointerY] = this.mapPointAt(event, map)
    this.tokenDrag = { token, map, pointerId: event.pointerId, pressedAt: [event.clientX, event.clientY],
                       started: false, start: [token.column, token.row], cell: [token.column, token.row],
                       passage: this.passageFor(token, map),
                       grab: [pointerX - token.column * cellSize, pointerY - token.row * cellSize] }
  }

  dragToken(event) {
    const drag = this.tokenDrag
    if (!drag.started && !this.movedFrom(drag.pressedAt, event)) return

    if (!drag.started) this.showReach(drag)
    drag.started = true
    const [pointerX, pointerY] = this.mapPointAt(event, drag.map)
    drag.corner = [pointerX - drag.grab[0], pointerY - drag.grab[1]]
    drag.cell = walkTowards(drag.cell, this.cellInsideTheGrid(cellUnderCentre(drag.corner)), drag.passage,
                            (cell) => !drag.reach || drag.reach.has(cell.join(",")))
    this.showDraggedToken(drag)
    this.showDistance(drag, event)
  }

  // As in the game room on a player's turn: a hero sees where its speed takes it, the rest of the map darkened, and
  // stops at its edge; the game master's creatures only an indication, lighter, he may go further
  showReach(drag) {
    const reach = this.reachOf(drag.token)
    const byTheRules = drag.map === this.playersMapTarget
    if (byTheRules) drag.reach = reach
    drag.costs = reach
    fadeIn(renderReachVeil(drag.map, reach, [this.columnsValue, this.rowsValue], { indicative: !byTheRules }))
  }

  reachOf(token) {
    return reachableCells([token.column, token.row], this.playersPassage(token), [this.columnsValue, this.rowsValue],
                          token.speed)
  }

  showDraggedToken(drag) {
    const tokenGroup = this.tokenGroupOf(drag.token, drag.map)
    if (!tokenGroup) return

    leaveGhostAtStart(drag.map, tokenGroup)
    tokenGroup.style.transition = ""
    placeTokenAt(tokenGroup, drag.token, heldCorner(drag))
    tokenGroup.parentElement.appendChild(tokenGroup)
  }

  showDistance(drag, event) {
    const scene = this.sceneTarget.getBoundingClientRect()
    this.moveBubbleTarget.textContent = this.distanceText(drag.costs.get(drag.cell.join(",")))
    this.moveBubbleTarget.style.left = `${event.clientX - scene.left + 16}px`
    this.moveBubbleTarget.style.top = `${event.clientY - scene.top - 36}px`
    this.moveBubbleTarget.hidden = false
  }

  // The cost of the cell, read in the reach; beyond it (the game master), its distance in a straight line
  distanceText(cells) {
    const counted = cells ?? this.straightCells(this.tokenDrag)
    const language = document.documentElement.lang || "en"
    const distance = new Intl.NumberFormat(language, { maximumFractionDigits: 1 }).format(counted * this.cellLengthValue)
    return this.messagesValue.distance.replace("__distance__", distance)
  }

  straightCells({ start, cell }) {
    return Math.max(Math.abs(cell[0] - start[0]), Math.abs(cell[1] - start[1]))
  }

  async dropToken() {
    const drag = this.tokenDrag
    this.endTokenDrag(drag)
    if (!drag.started) return this.showOrHide(drag)

    const target = this.cellHoldsAnotherToken(drag.cell, drag.token) ? drag.start : drag.cell
    await this.slideTokenTo(drag, target)
    Object.assign(drag.token, { column: target[0], row: target[1] })
    this.clearTransforms(drag.token)
    this.drawTokens()
    if (!sameCell(target, drag.start)) this.tellTheMove(drag)
  }

  cancelTokenDrag() {
    const drag = this.tokenDrag
    if (!drag) return

    this.endTokenDrag(drag)
    this.clearTransforms(drag.token)
    this.drawTokens()
  }

  endTokenDrag(drag) {
    this.tokenDrag = null
    this.moveBubbleTarget.hidden = true
    drag.map.querySelector("[data-drag-ghost]")?.remove()
    drag.map.querySelector("[data-reach-veil]")?.remove()
  }

  slideTokenTo(drag, [column, row]) {
    const tokenGroup = this.tokenGroupOf(drag.token, drag.map)
    if (!tokenGroup) return Promise.resolve()

    const duration = motionReduced() ? 0 : snapDuration
    tokenGroup.style.transition = `transform ${duration}ms ease-out`
    placeTokenAt(tokenGroup, drag.token, [column * cellSize, row * cellSize])
    return new Promise((resolve) => setTimeout(resolve, duration))
  }

  // The token now stands on its new cell: drawn there again, on both sides
  clearTransforms(token) {
    if (!token) return

    this.maps().forEach((map) => this.tokenGroupOf(token, map)?.remove())
  }

  tokenGroupOf(token, map) {
    return map.querySelector(`[data-board-token-id="${token.id}"]`)
  }

  tokenUnder(event, map) {
    const group = document.elementFromPoint(event.clientX, event.clientY)?.closest("[data-board-token-id]")
    if (!group || !map.contains(group)) return null

    return this.tokens.find((token) => String(token.id) === group.dataset.boardTokenId)
  }

  mayMove(token, map) {
    return map === this.gameMasterMapTarget || token.kind === "pc"
  }

  // The game master passes everywhere; a hero stops at a wall and before a blocked cell, and goes around the others
  passageFor(token, map) {
    return map === this.gameMasterMapTarget ? null : this.playersPassage(token)
  }

  playersPassage(token) {
    const others = this.tokens.filter((other) => other !== token).map((other) => [other.column, other.row])
    return passageOf([...this.walls.cells, ...others], this.walls.sides)
  }

  cellHoldsAnotherToken([column, row], token) {
    return this.tokens.some((other) => other !== token && other.column === column && other.row === row)
  }

  movedFrom([pressedX, pressedY], event) {
    return Math.hypot(event.clientX - pressedX, event.clientY - pressedY) > clickMovementTolerance
  }

  mapPointAt(event, map) {
    const point = new DOMPoint(event.clientX, event.clientY).matrixTransform(map.getScreenCTM().inverse())
    return [point.x, point.y]
  }

  cellInsideTheGrid([column, row]) {
    return [Math.min(Math.max(column, 0), this.columnsValue - 1), Math.min(Math.max(row, 0), this.rowsValue - 1)]
  }

  // A click of the game master on one of his creatures shows it to the players, or hides it again
  showOrHide({ token, map }) {
    if (map !== this.gameMasterMapTarget || token.kind === "pc") return

    token.hidden = !token.hidden
    this.drawTokens()
    if (!token.hidden) fadeIn(this.tokenGroupOf(token, this.playersMapTarget))
    const message = token.hidden ? this.messagesValue.hidden_again : this.messagesValue.revealed
    this.say(message.replace("%{name}", token.name), { fromTheGameMaster: true })
  }

  tellTheMove(drag) {
    this.tellTheMoveOf(drag.token, drag.costs.get(drag.cell.join(",")) ?? this.straightCells(drag))
  }

  tellTheMoveOf(token, cells, way = [[token.column, token.row]]) {
    this.say(this.messagesValue.moved.replace("%{name}", token.name).replace("%{distance}", this.distanceText(cells)))
    if (token.kind !== "pc") return

    this.springTheTrap(token, way)
    if (!this.warned) this.warnOfTheGoblins()
  }

  // Only the game master saw it: the players learn of it from him
  springTheTrap(token, way) {
    if (this.trapSprung || !way.some((cell) => sameCell(cell, this.trapCell()))) return

    this.trapSprung = true
    this.say(this.messagesValue.trap.replace("%{name}", token.name), { fromTheGameMaster: true })
    this.maps().forEach((map) => floatDamage(map, [token.column, token.row], this.messagesValue.damage))
    this.showTheTrapToThePlayers()
  }

  showTheTrapToThePlayers() {
    const tokensLayer = this.layers.get(this.playersMapTarget)
    const trapLayer = createSvgElement("g", {}, this.playersMapTarget)
    tokensLayer.before(trapLayer)
    renderEvents(trapLayer, [{ ...this.trapValue, hidden: false }])
    fadeIn(trapLayer)
  }

  warnOfTheGoblins() {
    this.warned = true
    this.goblinsWarning = setTimeout(() => this.say(this.messagesValue.goblins, { fromTheGameMaster: true }),
                                     goblinsWarningDelay)
  }

  say(text, { fromTheGameMaster = false } = {}) {
    const line = document.createElement("li")
    line.className = "motion-safe:animate-toast-in"
    if (fromTheGameMaster) {
      const speaker = document.createElement("strong")
      speaker.className = "mr-1.5 font-semibold text-brass"
      speaker.textContent = this.messagesValue.game_master
      line.append(speaker)
    }
    line.append(text)
    this.chatTarget.append(line)
    while (this.chatTarget.children.length > chatLinesKept) this.chatTarget.firstElementChild.remove()
  }
}
