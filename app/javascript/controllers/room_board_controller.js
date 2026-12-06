import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { createSvgElement } from "map_editor/svg"
import { renderBoardTokens, drawToken } from "map_editor/token_renderer"
import { refusedMark } from "map_editor/palette"
import { renderAimMarks } from "map_editor/aim_marks"
import { renderWalkTrails } from "map_editor/walk_trails"
import { passageOf, walkTowards, pathCost, reachableCells, sameCell } from "map_editor/board_moves"
import { renderReachVeil } from "map_editor/reach_renderer"
import { currentCall } from "video_call_room"
import { tableLanguageHeaders } from "table_language"

const CELL_SIZE = 24
const ghostOpacity = 0.4
// The tokens a player's token walks around: anything but its allies (CreaturesInTheWay)
const creatureKinds = ["monster", "npc"]
// The token in hand under the pointer: plain enough to be seen, a little transparent to show the cell under it
const handOpacity = 0.8
const refusedHandOpacity = 0.45
const clickMovementTolerance = 5
const menuGap = 8
// The token dropped slides to the centre of its cell
const snapDuration = 100
const veilFadeDuration = 150

// The label of the creature in hand follows the pointer from this width, this far under and right of it
const POINTER_HINT_MEDIA = "(min-width: 768px)"
const POINTER_HINT_OFFSET = 18

export default class extends Controller {
  static targets = ["map", "tokens", "creaturePlacer", "hint", "hintName", "tokenMenu", "tokenMenuTitle", "tokenAsideButton",
                    "tokenVisibilityButton", "tokenPrivateMessageButton", "moveBubble",
                    "handToken", "hintKeys"]
  static values = { hint: String, hintKeys: String, tokensUrl: String, showLabel: String, hideLabel: String,
                    gameMaster: Boolean, cellLength: Number, distanceLabel: String, cellsLabels: Object,
                    movesLeftLabel: String }

  mapTargetConnected() {
    this.drawTokens()
    this.creaturePlacerTargets.forEach((button) => this.showCreaturePlacer(button))
  }

  mapTargetDisconnected() {
    this.dropCreature()
    this.closeTokenMenu()
    this.creaturePlacerTargets.forEach((button) => this.showCreaturePlacer(button))
  }

  tokensTargetConnected() {
    this.drawTokens()
    this.followTheTokenMenu()
    this.creaturePlacerTargets.forEach((button) => this.showCreaturePlacer(button))
    this.followTheDragAfterDrawing()
  }

  // A list of the tokens drawn late (the answer to a drop waits for the slide, a message of the table may come after
  // a newer one) never puts back an older place, alone or inside a whole board. Compared when it is drawn, not when
  // it arrives: two lists come in the same frame, both before either is drawn
  skipOlderTokens(event) {
    const render = event.detail.render
    event.detail.render = async (stream) => {
      if (stream.action === "replace" && olderTokensList(stream)) return

      await render(stream)
    }
  }

  // The tokens drawn again during a drag (a message of the table): the drag goes on, unless someone else moved or took
  // away the token dragged
  followTheDragAfterDrawing() {
    const drag = this.tokenDrag
    if (!drag?.started) return

    const now = this.tokenData(String(drag.token.id))
    now && sameCell([now.column, now.row], drag.start) ? this.showDraggedToken(drag) : this.cancelTokenDrag()
  }

  creaturePlacerTargetConnected(button) {
    button.hidden = false
    this.showCreaturePlacer(button)
  }

  drawTokens() {
    if (!this.hasMapTarget || !this.hasTokensTarget) return

    const tokens = this.tokensOfTheMap()
    renderBoardTokens(this.tokensLayer(), tokens)
    if (this.gameMasterValue) renderWalkTrails(this.tokensLayer(), tokens, (cells) => this.distanceText(cells))
    renderAimMarks(this.tokensLayer(), tokens, this.attackAim)
  }

  // Told by the window « Attaquer » (turn_attack_form_controller.js): the creatures the weapon chosen reaches, lit on
  // the board, and the one chosen, aimed at from the attacker; an empty list once the window is gone
  aim({ detail: { attacker, reachable, chosen } }) {
    this.attackAim = reachable.length > 0 ? { attacker, reachable, chosen } : null
    if (this.hasMapTarget) renderAimMarks(this.tokensLayer(), this.tokensOfTheMap(), this.attackAim)
  }

  // Between the message to all the players and the one to a player alone, a token may be in both: drawn once, as the
  // shared tokens say (they come first in the page)
  tokensOfTheMap() {
    const mapId = this.mapTarget.dataset.gameMapId
    const tokensById = new Map()
    this.tokensTargets
      .filter((element) => !element.dataset.gameMapId || element.dataset.gameMapId === mapId)
      .flatMap((element) => JSON.parse(element.dataset.tokens))
      .forEach((token) => { if (!tokensById.has(token.id)) tokensById.set(token.id, token) })
    return [...tokensById.values()]
  }

  tokensLayer() {
    const layer = this.mapTarget.querySelector("[data-board-tokens-layer]") ||
      createSvgElement("g", { "data-board-tokens-layer": "" })
    this.mapTarget.appendChild(layer)
    return layer
  }

  showCreaturePlacer(button) {
    button.title = this.placerTitle(button)
    button.setAttribute("aria-disabled", String(button.title !== button.dataset.placeLabel))
  }

  placerTitle(button) {
    if (!this.hasMapTarget) return button.dataset.needsMapLabel
    if (this.alreadyPlaced(button)) return button.dataset.alreadyPlacedLabel

    return button.dataset.placeLabel
  }

  // One creature, one sheet: a character has one token a map (BoardToken#keep_one_token_of_a_character)
  alreadyPlaced(button) {
    if (!this.hasTokensTarget) return false

    const characterId = Number(button.dataset.roomBoardIdParam)
    return this.tokensOfTheMap().some((token) => token.character_id === characterId)
  }

  takeCreature(event) {
    if (event.currentTarget.getAttribute("aria-disabled") === "true") return
    if (this.creature?.id === event.params.id) return this.dropCreature()

    this.closeTokenMenu()
    this.creature = { id: event.params.id, name: event.params.name, kind: event.params.kind }
    this.pressCreaturePlacer(event.currentTarget)
    this.hintNameTarget.textContent = this.hintValue.replace("__NAME__", this.creature.name)
    this.hintKeysTarget.textContent = this.hintKeysValue
    this.hintTarget.hidden = false
    this.drawHandTokenInHint()
    this.element.setAttribute("data-placing", "")
    // The panel it was taken from, or the quick sheet, closes: the map is free to place it (decision of 29 November)
    this.dispatch("creature-taken")
  }

  dropCreature() {
    this.creature = null
    this.pressCreaturePlacer(null)
    if (this.hasHintTarget) this.hintTarget.hidden = true
    this.hideHand()
    this.element.removeAttribute("data-placing")
  }

  // The creature in hand, seen (decision of 29 November): its token in the bubble at the top, what is held even with
  // the pointer outside the map
  drawHandTokenInHint() {
    if (!this.hasHandTokenTarget) return

    this.handTokenTarget.replaceChildren()
    drawToken(this.handTokenTarget, CELL_SIZE / 2, CELL_SIZE / 2, this.creature)
  }

  // And on the map, the same token on the cell under the pointer, where a click would place it; refused there (a
  // token already on it, a blocked cell, outside the map), fainter and circled in dashed red
  followHand(event) {
    if (!this.creature || this.mapTarget.closest("[data-moving-map]")) return this.hideHand()

    const [column, row] = this.cellAt(event)
    const refused = !this.cellInMap(column, row) || this.cellTaken(column, row) || this.cellBlocked(column, row)
    this.hideHand()
    const hand = createSvgElement("g", { "data-hand-token": "", "pointer-events": "none",
                                          opacity: refused ? refusedHandOpacity : handOpacity }, this.mapTarget)
    const [centerX, centerY] = [(column + 0.5) * CELL_SIZE, (row + 0.5) * CELL_SIZE]
    drawToken(hand, centerX, centerY, this.creature)
    this.placeHintAtPointer(event)
    if (!refused) return

    createSvgElement("circle", { cx: centerX, cy: centerY, r: CELL_SIZE * 0.46, fill: "none", stroke: refusedMark,
                                 "stroke-width": 1.6, "stroke-dasharray": "3 2" }, hand)
  }

  hideHand() {
    if (this.hasMapTarget) this.mapTarget.querySelector("[data-hand-token]")?.remove()
    if (this.hasHintTarget) this.hintTarget.removeAttribute("data-at-pointer")
  }

  // From 768 px, the keys of the creature in hand under the pointer, a little to its right (decision of Anthony,
  // 5 December: the bubble above the strip hid the card of the turn); on a phone, the bubble stays at the top
  placeHintAtPointer({ clientX, clientY }) {
    if (!this.hasHintTarget || !window.matchMedia(POINTER_HINT_MEDIA).matches) return

    const room = this.hintTarget.offsetParent.getBoundingClientRect()
    this.hintTarget.style.left = `${clientX - room.left + POINTER_HINT_OFFSET}px`
    this.hintTarget.style.top = `${clientY - room.top + POINTER_HINT_OFFSET}px`
    this.hintTarget.setAttribute("data-at-pointer", "")
  }

  // Read on the grid of the map, not on the part shown (zoomed out, it shows more than the map)
  cellInMap(column, row) {
    const columns = Number(this.mapTarget.dataset.mapPreviewColumnsValue)
    const rows = Number(this.mapTarget.dataset.mapPreviewRowsValue)
    return column >= 0 && row >= 0 && column < columns && row < rows
  }

  pressCreaturePlacer(pressedButton) {
    this.creaturePlacerTargets.forEach((button) => button.setAttribute("aria-pressed", String(button === pressedButton)))
  }

  dropCreatureWithKeys() {
    if (document.querySelector("dialog[open]")) return

    this.closeTokenMenu()
    this.cancelTokenDrag()
    if (this.creature) this.dropCreature()
  }

  dropCreatureWithRightClick(event) {
    if (!this.creature) return

    event.preventDefault()
    this.dropCreature()
  }

  notePointerDown(event) {
    this.pointerDownAt = [event.clientX, event.clientY]
  }

  clickBoard(event) {
    if (this.pointerMovedSinceDown(event) || this.mapTarget.closest("[data-moving-map], [data-map-tool]")) return
    if (this.creature) return this.placeCreature(event)

    // A plain click on the map closes the open panels (decision of 29 November); never with a creature in hand, nor
    // after a drag, while moving the map or with a tool of the map in hand (room_map_tools_controller.js, returned above)
    this.dispatch("plain-click")
    this.closeTokenMenu()
  }

  // The menu of a token opens on a right click (decision of Anthony, 6 December); a creature or a tool of the map in
  // hand keeps its own right click, which drops it
  openTokenMenuWithRightClick(event) {
    if (event.defaultPrevented || this.creature || this.mapTarget.closest("[data-moving-map], [data-map-tool]")) return

    const token = this.tokenUnder(event)
    if (!token) return

    event.preventDefault()
    this.dispatch("plain-click")
    this.openTokenMenu(token)
  }

  // A player has no menu of tokens nor creature to place: a plain click only closes the open panels. On the token of
  // another player, while in the video call, it opens the menu of that player in the call, beside the token (talk in
  // an aside, stop hearing them, their volume: Anthony's request of 1 December)
  clickBoardAsPlayer(event) {
    if (this.pointerMovedSinceDown(event) || this.mapTarget.closest("[data-moving-map]")) return

    const token = this.tokenUnder(event)
    if (this.aimAt(token)) return

    this.dispatch("plain-click")
    const identity = this.otherPersonInCall(token)
    if (!identity) return

    window.dispatchEvent(new CustomEvent("video-call:person-menu", {
      detail: { identity, name: token.dataset.name, box: token.getBoundingClientRect() }
    }))
  }

  // A creature lit by the window « Attaquer » clicked: chosen there (room-board:aim-token, read by
  // turn_attack_form_controller.js), the panels left open
  aimAt(token) {
    const tokenId = Number(token?.dataset.boardTokenId)
    if (!this.attackAim?.reachable.includes(tokenId)) return false

    window.dispatchEvent(new CustomEvent("room-board:aim-token", { detail: { tokenId } }))
    return true
  }

  // The player of a token, when one is in the video call and it is someone else, there too
  otherPersonInCall(token) {
    const identity = token?.dataset.videoIdentity
    const call = currentCall()
    return identity && call?.room.remoteParticipants.has(identity) ? identity : null
  }

  // « Message privé » on a player's token: the chat opens on « /mp » and the name of their character
  writePrivately() {
    const name = this.menuToken?.characterName
    this.closeTokenMenu()
    if (name) window.dispatchEvent(new CustomEvent("chat:whisper", { detail: { name } }))
  }

  toggleTokenAside() {
    const identity = this.menuToken?.videoIdentity
    this.closeTokenMenu()
    if (identity) window.dispatchEvent(new CustomEvent("video-call:aside", { detail: { identity } }))
  }

  // With the pointer capture of the board, the events reach the board itself: the token is the one under the pointer
  tokenUnder(event) {
    return document.elementFromPoint(event.clientX, event.clientY)?.closest("[data-board-token-id]")
  }

  pressToken(event) {
    if (this.tokenDrag) return this.cancelTokenDrag()
    if (event.button !== 0 || this.creature || this.mapTarget.closest("[data-moving-map], [data-map-tool]")) return

    const tokenGroup = this.tokenUnder(event)
    if (tokenGroup?.hasAttribute("data-settling")) return

    const token = this.tokenData(tokenGroup?.dataset.boardTokenId)
    if (!token || !this.mayMove(token)) return

    event.preventDefault()
    const [pointerX, pointerY] = this.mapPointAt(event)
    this.tokenDrag = { token, pointerId: event.pointerId, pressedAt: [event.clientX, event.clientY], started: false,
                       start: [token.column, token.row], cell: [token.column, token.row],
                       passage: this.passageForMoves(token), movesLeft: this.movesLeftOf(token), costs: new Map(),
                       grab: [pointerX - token.column * CELL_SIZE, pointerY - token.row * CELL_SIZE] }
  }

  dragToken(event) {
    const drag = this.tokenDrag
    if (!drag || event.pointerId !== drag.pointerId) return
    if (!drag.started && !this.movedFrom(drag.pressedAt, event)) return

    if (!drag.started) {
      this.closeTokenMenu()
      this.showReach(drag)
    }
    drag.started = true
    const [pointerX, pointerY] = this.mapPointAt(event)
    drag.corner = [pointerX - drag.grab[0], pointerY - drag.grab[1]]
    drag.cell = walkTowards(drag.cell, this.cellInsideTheGrid(cellUnderCentre(drag.corner)), drag.passage,
                            (cell) => this.withinMovesLeft(drag, cell))
    this.showDraggedToken(drag)
    this.showDistance(drag, event)
  }

  // On its turn, a player's token sees where it can still go (decision of 4 December): the rest of the map darkened.
  // Worked out once a drag: the walk stops at its edge, the bubble reads its costs. Out of the turns, and for the game
  // master (his creatures too), lighter, for information only: it may go further (Anthony's requests of 6 December)
  showReach(drag) {
    const size = this.gridSize()
    if (drag.movesLeft) {
      drag.reach = reachableCells(drag.start, drag.passage, size, drag.movesLeft.cells, drag.movesLeft.nextDiagonalDoubled)
      return fadeIn(renderReachVeil(this.mapTarget, drag.reach, size))
    }
    const indication = this.indicativeMovesOf(drag.token)
    if (!indication) return

    const speedReach = reachableCells(drag.start, this.playersPassage(drag.token), size, indication.cells,
                                      indication.nextDiagonalDoubled)
    fadeIn(renderReachVeil(this.mapTarget, speedReach, size, { indicative: true }))
  }

  // On its turn, what is left of its moves (the card of the turn); out of it, one turn of its speed
  indicativeMovesOf(token) {
    const movement = document.getElementById(`turn-movement-${token.id}`)
    if (movement) {
      return { cells: Number(movement.dataset.remainingCells),
               nextDiagonalDoubled: movement.dataset.nextDiagonalDoubled === "true" }
    }
    return token.speed ? { cells: token.speed, nextDiagonalDoubled: false } : null
  }

  withinMovesLeft(drag, cell) {
    return !drag.reach || drag.reach.has(cell.join(","))
  }

  // The cheapest way from the start, as the server counts it (from the alternation of diagonals the turn left), never
  // the whole way of the pointer; counted once a cell
  costFromStart(drag, cell) {
    const key = cell.join(",")
    if (drag.reach) return drag.reach.get(key) ?? null

    if (!drag.costs.has(key)) drag.costs.set(key, pathCost(drag.start, cell, drag.passage, this.gridSize()))
    return drag.costs.get(key)
  }

  async dropToken(event) {
    const drag = this.tokenDrag
    if (!drag || event.pointerId !== drag.pointerId) return

    this.endTokenDrag()
    if (!drag.started) return

    if (sameCell(drag.cell, drag.start)) return this.sendTokenBack(drag)
    if (this.cellHoldsAnotherToken(drag.cell, drag.token.id)) return this.walkUpTo(drag)

    const [column, row] = drag.cell
    const [response] = await Promise.all([
      this.requestTokenChange(`${this.tokensUrlValue}/${drag.token.id}/move`, "PATCH", { column, row }),
      this.slideTokenTo(drag.token, drag.cell)
    ])
    if (!response?.ok) return this.sendTokenBack(drag)

    Turbo.renderStreamMessage(await response.text())
  }

  // Dropped on an ally: back to its start, then it walks the way the server gives it, stopped on the last free cell
  // before (Anthony's decision of 6 December). The game master never puts a token on another: sent back
  async walkUpTo(drag) {
    if (this.gameMasterValue) return this.sendTokenBack(drag)

    await this.slideTokenTo(drag.token, drag.start)
    const tokenGroup = this.tokenGroupOf(drag.token)
    tokenGroup?.removeAttribute("data-settling")
    const [column, row] = drag.cell
    const response = await this.requestTokenChange(`${this.tokensUrlValue}/${drag.token.id}/move`, "PATCH", { column, row })
    response?.ok ? Turbo.renderStreamMessage(await response.text()) : this.drawTokens()
  }

  // Refused: the token slides back to its start, then is drawn again as the others see it
  async sendTokenBack(drag) {
    await this.slideTokenTo(drag.token, drag.start)
    this.drawTokens()
  }

  // Resolved once the token is on its cell, at once when the device asks for less motion. Its data still holds its
  // former cell until the tokens are drawn again: it can't be taken meanwhile
  slideTokenTo(token, [column, row]) {
    const tokenGroup = this.tokenGroupOf(token)
    if (!tokenGroup) return Promise.resolve()

    tokenGroup.setAttribute("data-settling", "")
    const duration = motionReduced() ? 0 : snapDuration
    tokenGroup.style.transition = `transform ${duration}ms ease-out`
    placeTokenAt(tokenGroup, token, [column * CELL_SIZE, row * CELL_SIZE])
    return new Promise((resolve) => setTimeout(resolve, duration))
  }

  cancelTokenDrag() {
    if (!this.tokenDrag) return

    this.endTokenDrag()
    this.drawTokens()
  }

  endTokenDrag() {
    this.tokenDrag = null
    if (this.hasMoveBubbleTarget) this.moveBubbleTarget.hidden = true
    this.mapTarget.querySelector("[data-drag-ghost]")?.remove()
    this.mapTarget.querySelector("[data-reach-veil]")?.remove()
  }

  tokenData(tokenId) {
    return tokenId && this.tokensOfTheMap().find((token) => String(token.id) === tokenId)
  }

  // The game master moves every token; a player the tokens of their character and of its companions, and during the
  // turns only on its turn (decision of 3 December)
  mayMove(token) {
    if (this.gameMasterValue) return true
    if (this.turnsRunning() && this.currentTurnTokenId() !== token.id) return false

    const ownTokens = this.tokensTargets.find((element) => element.dataset.movableCharacterIds)
    return JSON.parse(ownTokens?.dataset.movableCharacterIds ?? "[]").includes(token.character_id)
  }

  // The strip of the fighters says whether the turns run and whose turn it is (game_rooms/_combat_strip)
  turnsRunning() {
    return this.combatStrip?.dataset.combatStripStateValue === "running"
  }

  currentTurnTokenId() {
    return Number(this.combatStrip?.dataset.currentTokenId)
  }

  get combatStrip() {
    return document.getElementById("game-room-combat-strip")
  }

  // What is left of the moves of a player's token on its turn, read in the panel of the turn (sent again after each
  // drop); none for the game master (his quick sheet shows it too), outside its turn, or without a speed
  movesLeftOf(token) {
    const movement = !this.gameMasterValue && document.getElementById(`turn-movement-${token.id}`)
    if (!movement) return null

    return { cells: Number(movement.dataset.remainingCells),
             nextDiagonalDoubled: movement.dataset.nextDiagonalDoubled === "true" }
  }

  // The game master passes everywhere; a player stops at a wall, before a blocked cell and goes around the enemies
  // and the NPCs they see (MapPassage, CreaturesInTheWay)
  passageForMoves(token) {
    return this.gameMasterValue ? null : this.playersPassage(token)
  }

  playersPassage(token) {
    const { blockedCells, blockedSides } = this.mapTarget.dataset
    const creatures = this.tokensOfTheMap()
      .filter((other) => other.id !== token.id && creatureKinds.includes(other.kind) && !other.down && !other.hidden)
      .map((creature) => [creature.column, creature.row])
    return passageOf([...JSON.parse(blockedCells ?? "[]"), ...creatures], JSON.parse(blockedSides ?? "[]"))
  }

  movedFrom([pressedX, pressedY], event) {
    return Math.hypot(event.clientX - pressedX, event.clientY - pressedY) > clickMovementTolerance
  }

  cellInsideTheGrid([column, row]) {
    const [columns, rows] = this.gridSize()
    return [Math.min(Math.max(column, 0), columns - 1), Math.min(Math.max(row, 0), rows - 1)]
  }

  gridSize() {
    const { mapPreviewColumnsValue: columns, mapPreviewRowsValue: rows } = this.mapTarget.dataset
    return [Number(columns), Number(rows)]
  }

  showDraggedToken(drag) {
    const tokenGroup = this.tokenGroupOf(drag.token)
    if (!tokenGroup) return

    this.leaveGhostAtStart(tokenGroup)
    tokenGroup.style.transition = ""
    placeTokenAt(tokenGroup, drag.token, heldCorner(drag))
    tokenGroup.parentElement.appendChild(tokenGroup)
  }

  tokenGroupOf(token) {
    if (!this.hasMapTarget) return null

    return this.mapTarget.querySelector(`[data-board-token-id="${token.id}"]`)
  }

  // A faded copy of the token on its starting cell, for the one who drags it only; it takes no pointer and no id, so
  // nothing picks it. Put back after the tokens are drawn again, taken away with the drag (endTokenDrag)
  leaveGhostAtStart(tokenGroup) {
    if (this.mapTarget.querySelector("[data-drag-ghost]")) return

    const ghost = tokenGroup.cloneNode(true)
    ghost.removeAttribute("data-board-token-id")
    ghost.style.removeProperty("transform")
    ghost.setAttribute("data-drag-ghost", "")
    ghost.setAttribute("opacity", ghostOpacity)
    ghost.setAttribute("pointer-events", "none")
    giveOwnClipIds(ghost)
    tokenGroup.before(ghost)
  }

  // « 4,5 m », and on its turn what is left (« 4,5 m · reste 0 m »)
  showDistance(drag, event) {
    const cells = this.costFromStart(drag, drag.cell) ?? 0
    const moved = this.distanceText(cells)
    const room = this.element.getBoundingClientRect()
    this.moveBubbleTarget.textContent = drag.movesLeft
      ? this.movesLeftLabelValue.replace("__MOVED__", moved).replace("__LEFT__", this.distanceText(drag.movesLeft.cells - cells))
      : moved
    this.moveBubbleTarget.style.left = `${event.clientX - room.left + 16}px`
    this.moveBubbleTarget.style.top = `${event.clientY - room.top - 36}px`
    this.moveBubbleTarget.hidden = false
  }

  // In the distance of the template (« 7,5 m »); in cells when it gives none
  distanceText(cells) {
    const language = document.documentElement.lang || "en"
    if (this.cellLengthValue > 0) {
      const distance = new Intl.NumberFormat(language, { maximumFractionDigits: 1 }).format(cells * this.cellLengthValue)
      return this.distanceLabelValue.replace("__DISTANCE__", distance)
    }
    const form = new Intl.PluralRules(language).select(cells)
    return (this.cellsLabelsValue[form] ?? this.cellsLabelsValue.other).replace("__COUNT__", cells)
  }

  cellHoldsAnotherToken([column, row], tokenId) {
    return this.tokensOfTheMap().some((token) => token.id !== tokenId && token.column === column && token.row === row)
  }

  pointerMovedSinceDown(event) {
    if (!this.pointerDownAt) return false

    const [downX, downY] = this.pointerDownAt
    return Math.hypot(event.clientX - downX, event.clientY - downY) > clickMovementTolerance
  }

  placeCreature(event) {
    const [column, row] = this.cellAt(event)
    if (column < 0 || row < 0 || this.cellTaken(column, row) || this.cellBlocked(column, row)) return

    this.sendTokenRequest(this.tokensUrlValue, "POST", { character_id: this.creature.id, column, row })
    this.dropCreature()
  }

  // Read on the map, which follows the blocked zones painted during the game (room_map_tools_controller.js)
  cellBlocked(column, row) {
    const blockedCells = JSON.parse(this.mapTarget.dataset.blockedCells ?? "[]")
    return blockedCells.some(([blockedColumn, blockedRow]) => blockedColumn === column && blockedRow === row)
  }

  cellTaken(column, row) {
    return JSON.parse(this.tokensTarget.dataset.tokens).some((token) => token.column === column && token.row === row)
  }

  mapPointAt(event) {
    const point = new DOMPoint(event.clientX, event.clientY).matrixTransform(this.mapTarget.getScreenCTM().inverse())
    return [point.x, point.y]
  }

  cellAt(event) {
    const [mapX, mapY] = this.mapPointAt(event)
    return [Math.floor(mapX / CELL_SIZE), Math.floor(mapY / CELL_SIZE)]
  }

  // A list of tokens that arrives (a player who moves) leaves the menu open on its token, told what changed (shown or
  // hidden, renamed); it closes only once its token is gone from the map
  followTheTokenMenu() {
    if (!this.menuToken) return

    const token = this.hasMapTarget && this.mapTarget.querySelector(`[data-board-token-id="${this.menuToken.id}"]`)
    token ? this.openTokenMenu(token, { keepFocus: true }) : this.closeTokenMenu()
  }

  openTokenMenu(token, { keepFocus = false } = {}) {
    this.menuToken = { id: token.dataset.boardTokenId, hidden: token.dataset.hidden === "true",
                       characterName: token.dataset.characterName, player: token.dataset.kind === "pc",
                       videoIdentity: this.otherPersonInCall(token) }
    this.showAsideButton()
    this.tokenMenuTitleTarget.textContent = token.dataset.name
    this.tokenPrivateMessageButtonTarget.hidden = !this.menuToken.player
    this.showVisibilityButton()
    this.tokenMenuTarget.hidden = false
    this.placeTokenMenuBeside(token)
    if (!keepFocus) this.tokenVisibilityButtonTarget.focus({ focusVisible: false })
  }

  showVisibilityButton() {
    const button = this.tokenVisibilityButtonTarget
    const label = this.menuToken.hidden ? this.showLabelValue : this.hideLabelValue
    button.dataset.tokenHidden = String(this.menuToken.hidden)
    button.setAttribute("aria-label", label)
    button.title = label
  }

  showAsideButton() {
    const button = this.tokenAsideButtonTarget
    const inAside = Boolean(this.menuToken.videoIdentity) && currentCall()?.asideWith === this.menuToken.videoIdentity
    const label = inAside ? button.dataset.endLabel : button.dataset.startLabel
    button.hidden = !this.menuToken.videoIdentity
    button.setAttribute("aria-pressed", String(inAside))
    button.setAttribute("aria-label", label)
    button.title = label
  }

  placeTokenMenuBeside(token) {
    const room = this.element.getBoundingClientRect()
    const tokenBox = token.getBoundingClientRect()
    const menuWidth = this.tokenMenuTarget.offsetWidth
    const fitsOnTheRight = tokenBox.right + menuGap + menuWidth < room.right
    const left = fitsOnTheRight ? tokenBox.right + menuGap : tokenBox.left - menuGap - menuWidth
    this.tokenMenuTarget.style.left = `${left - room.left}px`
    this.tokenMenuTarget.style.top = `${tokenBox.top - room.top}px`
  }

  closeTokenMenu() {
    this.menuToken = null
    if (this.hasTokenMenuTarget) this.tokenMenuTarget.hidden = true
  }

  toggleTokenVisibility() {
    if (!this.menuToken) return

    this.sendTokenRequest(this.tokenUrl(), "PATCH", { hidden: !this.menuToken.hidden })
  }

  removeToken() {
    if (!this.menuToken) return

    this.sendTokenRequest(this.tokenUrl(), "DELETE")
  }

  tokenUrl() {
    return `${this.tokensUrlValue}/${this.menuToken.id}`
  }

  async sendTokenRequest(url, method, fields = {}) {
    const response = await this.requestTokenChange(url, method, fields)
    if (!response?.ok) return this.drawTokens()

    Turbo.renderStreamMessage(await response.text())
  }

  requestTokenChange(url, method, fields = {}) {
    const body = new FormData()
    Object.entries(fields).forEach(([name, value]) => body.append(name, value))
    return fetch(url, { method, body, headers: turboStreamHeaders() }).catch(() => null)
  }
}

// The incoming list replacing a shown one: older for the same map, it is left aside
const olderTokensList = (stream) => {
  const shown = document.getElementById(stream.target)
  const incoming = stream.templateElement.content.firstElementChild
  if (!shown || !incoming) return false
  if (olderTokens(incoming.dataset, shown.dataset)) return true

  keepNewerTokensInside(incoming)
  return false
}

// A whole board (the game master changed the map): drawn, but a list of the tokens inside it older than the one shown
// gives way to the shown one
const keepNewerTokensInside = (incoming) => {
  incoming.querySelectorAll("[data-tokens-version]").forEach((incomingList) => {
    const shownList = document.getElementById(incomingList.id)
    if (!shownList || !olderTokens(incomingList.dataset, shownList.dataset)) return

    incomingList.replaceWith(shownList.cloneNode(true))
  })
}

const olderTokens = (incoming, shown) => {
  if (!incoming.tokensVersion || !shown.tokensVersion) return false

  return incoming.tokensMapId === shown.tokensMapId && Number(incoming.tokensVersion) < Number(shown.tokensVersion)
}

const cellUnderCentre = ([left, top]) => {
  return [Math.floor((left + CELL_SIZE / 2) / CELL_SIZE), Math.floor((top + CELL_SIZE / 2) / CELL_SIZE)]
}

// The token follows the pointer, its centre kept inside the cell it can reach: a wall or the edge of the map holds it back
const heldCorner = ({ corner: [left, top], cell: [column, row] }) => {
  const half = CELL_SIZE / 2
  return [clamp(left, column * CELL_SIZE - half, column * CELL_SIZE + half),
          clamp(top, row * CELL_SIZE - half, row * CELL_SIZE + half)]
}

// A style rather than the transform attribute: only a style slides with a transition
const placeTokenAt = (tokenGroup, token, [left, top]) => {
  tokenGroup.style.transform = `translate(${left - token.column * CELL_SIZE}px, ${top - token.row * CELL_SIZE}px)`
}

const clamp = (value, lowest, highest) => {
  return Math.min(Math.max(value, lowest), highest)
}

const motionReduced = () => {
  return window.matchMedia("(prefers-reduced-motion: reduce)").matches
}

// From transparent to seen, at once when the device asks for less motion
const fadeIn = (element) => {
  if (motionReduced()) return

  element.style.opacity = "0"
  element.style.transition = `opacity ${veilFadeDuration}ms ease-out`
  element.getBoundingClientRect()
  element.style.opacity = "1"
}

// A copy of a token keeps the clip of its picture: its own id, an id being unique in the page
const giveOwnClipIds = (copy) => {
  copy.querySelectorAll("clipPath").forEach((clip) => {
    const ownId = `${clip.id}-ghost`
    copy.querySelectorAll(`[clip-path="url(#${clip.id})"]`).forEach((clipped) => {
      clipped.setAttribute("clip-path", `url(#${ownId})`)
    })
    clip.id = ownId
  })
}

const turboStreamHeaders = () => {
  return { Accept: "text/vnd.turbo-stream.html",
           "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content ?? "",
           ...tableLanguageHeaders() }
}
