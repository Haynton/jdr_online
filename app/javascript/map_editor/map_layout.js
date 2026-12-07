// The drawing of a map while it is edited, and what a stroke of the editor may change. Sent to the server as the
// layout that MapLayoutValidator checks, which describes each of its keys
import { cellKey, cellPosition, cellSize, sideKey } from "map_editor/square_grid"
import { doorKey } from "map_edges"
import { objectOf, footprintSize } from "map_objects"

export const layoutVersion = 1
// How close to a side the pointer must be for the eraser to take its wall rather than the floor of the cell
const eraserReach = 5

export default class MapLayout {
  constructor({ floors = {}, edges = {}, objects = [], mode = "draw", picture = null, blocked = [],
                blocked_sides: blockedSides = [], tokens = [], events = [] } = {}, grid) {
    this.grid = grid
    this.floors = new Map(Object.entries(floors))
    this.edges = new Map(Object.entries(edges))
    this.objects = objects.map((placedObject) => ({ ...placedObject }))
    this.mode = mode
    this.picture = picture && { ...picture }
    this.blocked = new Set(blocked)
    this.blockedSides = new Set(blockedSides)
    this.tokens = tokens.map((token) => ({ ...token }))
    this.events = events.map((event) => ({ ...event }))
  }

  // What is painted or put only once there is some, as the server keeps it
  toJSON() {
    const drawing = { version: layoutVersion, floors: Object.fromEntries(this.floors),
                      edges: Object.fromEntries(this.edges), objects: this.objects, mode: this.mode }
    if (this.picture) drawing.picture = this.picture
    if (this.blocked.size > 0) drawing.blocked = [...this.blocked]
    if (this.blockedSides.size > 0) drawing.blocked_sides = [...this.blockedSides]
    if (this.tokens.length > 0) drawing.tokens = this.tokens
    if (this.events.length > 0) drawing.events = this.events
    return drawing
  }

  isPicture() {
    return this.mode === "picture"
  }

  // A copy of the drawing as it is, with the size of its grid, to come back to it (undo, redo)
  snapshot() {
    return JSON.stringify({ layout: this.toJSON(), columns: this.grid.columns, rows: this.grid.rows })
  }

  // Gives back the size of the grid of the copy: the editor makes its grid again when it changed
  restore(snapshot) {
    const { layout, columns, rows } = JSON.parse(snapshot)
    const { floors, edges, objects, mode = "draw", picture = null, blocked = [], blocked_sides: blockedSides = [],
            tokens = [], events = [] } = layout
    this.floors = new Map(Object.entries(floors))
    this.edges = new Map(Object.entries(edges))
    this.objects = objects
    this.mode = mode
    this.picture = picture
    this.blocked = new Set(blocked)
    this.blockedSides = new Set(blockedSides)
    this.tokens = tokens
    this.events = events
    return { columns, rows }
  }

  // Whether something drawn would go out of a grid of that size, once moved by [columns, rows] (shiftFor)
  hasSomethingOutside(columns, rows, [columnShift, rowShift] = [0, 0]) {
    const isOutside = ([column, row]) => {
      const [newColumn, newRow] = [column + columnShift, row + rowShift]
      return newColumn < 0 || newRow < 0 || newColumn >= columns || newRow >= rows
    }
    return [...this.floors.keys()].some((key) => isOutside(cellPosition(key))) ||
      [...this.edges.keys()].some((key) => key.split("|").some((cell) => isOutside(cellPosition(cell)))) ||
      this.objects.some((placedObject) => this.cellsOf(placedObject).some(isOutside)) ||
      [...this.blocked].some((key) => isOutside(cellPosition(key))) ||
      [...this.blockedSides].some((key) => key.split("|").some((cell) => isOutside(cellPosition(cell)))) ||
      this.tokens.some((token) => isOutside([token.column, token.row])) ||
      this.events.some((event) => isOutside([event.column, event.row]))
  }

  // How far the drawing moves when the grid takes that size, so that it stays in the middle (Anthony's request: the
  // grid grows, or shrinks, on every side): half the columns and rows gained, or lost
  shiftFor(columns, rows) {
    return [centeringShift(this.grid.columns, columns), centeringShift(this.grid.rows, rows)]
  }

  // Everything drawn moved by whole cells: floors, walls and doors, objects, and the picture with them
  moveBy([columnShift, rowShift]) {
    if (!columnShift && !rowShift) return

    const moved = (key) => {
      const [column, row] = cellPosition(key)
      return [column + columnShift, row + rowShift]
    }
    this.floors = new Map([...this.floors].map(([key, floorKey]) => [cellKey(...moved(key)), floorKey]))
    this.edges = new Map([...this.edges].map(([key, edgeKey]) => [sideKey(...key.split("|").map(moved)), edgeKey]))
    this.objects = this.objects.map((placedObject) => ({ ...placedObject, column: placedObject.column + columnShift,
                                                          row: placedObject.row + rowShift }))
    this.blocked = new Set([...this.blocked].map((key) => cellKey(...moved(key))))
    this.blockedSides = new Set([...this.blockedSides].map((key) => sideKey(...key.split("|").map(moved))))
    this.tokens = this.tokens.map((token) => ({ ...token, column: token.column + columnShift, row: token.row + rowShift }))
    this.events = this.events.map((event) => ({ ...event, column: event.column + columnShift, row: event.row + rowShift }))
    if (this.picture) {
      this.picture = { ...this.picture, offset_x: this.picture.offset_x + columnShift * cellSize,
                       offset_y: this.picture.offset_y + rowShift * cellSize }
    }
  }

  // The drawing alone (floors, walls and doors, objects) with the size of its grid: kept by an editor when the map goes
  // on a picture, whose grid may cut it, and given back when it comes back to Draw (takeDrawingBack)
  keptDrawing() {
    return { columns: this.grid.columns, rows: this.grid.rows, floors: new Map(this.floors), edges: new Map(this.edges),
             objects: this.objects.map((placedObject) => ({ ...placedObject })) }
  }

  // The drawing kept, on its own grid: what was laid on the picture (blocked cells, events) stays where it still holds
  takeDrawingBack({ floors, edges, objects }, grid) {
    this.cropTo(grid)
    this.floors = new Map(floors)
    this.edges = new Map(edges)
    this.objects = objects.map((placedObject) => ({ ...placedObject }))
  }

  // What goes out of the new grid is taken out: floors, walls and doors, objects that do not hold in it whole
  cropTo(grid) {
    const isOutside = ([column, row]) => !grid.inside(column, row)
    this.floors = new Map([...this.floors].filter(([key]) => !isOutside(cellPosition(key))))
    this.edges = new Map([...this.edges].filter(([key]) => !key.split("|").some((cell) => isOutside(cellPosition(cell)))))
    this.objects = this.objects.filter((placedObject) => !this.cellsOf(placedObject).some(isOutside))
    this.blocked = new Set([...this.blocked].filter((key) => !isOutside(cellPosition(key))))
    this.blockedSides = new Set([...this.blockedSides].filter((key) => {
      return !key.split("|").some((cell) => isOutside(cellPosition(cell)))
    }))
    this.tokens = this.tokens.filter((token) => !isOutside([token.column, token.row]))
    this.events = this.events.filter((event) => !isOutside([event.column, event.row]))
    this.grid = grid
  }

  isEmpty() {
    return this.floors.size === 0 && this.edges.size === 0 && this.objects.length === 0 && this.blocked.size === 0 &&
      this.blockedSides.size === 0 && this.tokens.length === 0 && this.events.length === 0
  }

  // Every token taken off the map (Anthony's decision of 2 December, when the map changes between drawn and picture:
  // the cells a token may stand on are not the same, a token could be left beyond the walls)
  removeTokens() {
    this.tokens = []
  }

  clear() {
    this.floors.clear()
    this.edges.clear()
    this.objects = []
    this.blocked.clear()
    this.blockedSides.clear()
    this.tokens = []
    this.events = []
  }

  eventAt(column, row) {
    return this.events.find((event) => event.column === column && event.row === row)
  }

  // One event a cell, on a token or not (the token of a player walks onto it); hidden from the players at first, the
  // game master shows it if he wants. true when it was put
  placeEvent(key, column, row) {
    if (!this.grid.inside(column, row) || this.eventAt(column, row)) return false

    this.events.push({ key, column, row, hidden: true })
    return true
  }

  removeEventAt(column, row) {
    const event = this.eventAt(column, row)
    if (!event) return false

    this.events = this.events.filter((candidate) => candidate !== event)
    return true
  }

  eventHidden(column, row) {
    return this.eventAt(column, row)?.hidden !== false
  }

  hideEvent(column, row, hidden) {
    const event = this.eventAt(column, row)
    if (!event || this.eventHidden(column, row) === hidden) return false

    event.hidden = hidden
    return true
  }

  tokenAt(column, row) {
    return this.tokens.find((token) => token.column === column && token.row === row)
  }

  // Free, not painted blocked and, on a drawn map, on a floor (Anthony's request: never where a token cannot stand)
  mayHoldToken(column, row) {
    if (!this.grid.inside(column, row) || this.tokenAt(column, row) || this.isBlocked(column, row)) return false

    return this.isPicture() || this.floors.has(cellKey(column, row))
  }

  // One token a cell; the same character as many times as wanted (a band). true when it was put
  placeToken(characterId, column, row) {
    if (!this.mayHoldToken(column, row)) return false

    this.tokens.push({ character_id: characterId, column, row })
    return true
  }

  // A character one of a kind has one token: put elsewhere, it moves there, keeping whether it starts hidden (when
  // nothing says it, a player character is shown at first, a creature hidden: BoardToken.hidden_at_first?)
  placeSingleToken(characterId, column, row, shownAtFirst) {
    if (!this.mayHoldToken(column, row)) return false

    const placed = this.tokens.find((token) => token.character_id === characterId)
    this.tokens = this.tokens.filter((token) => token !== placed)
    this.tokens.push({ character_id: characterId, column, row, hidden: placed?.hidden ?? !shownAtFirst })
    return true
  }

  tokenStartsHidden(column, row) {
    return this.tokenAt(column, row)?.hidden !== false
  }

  startTokenHidden(column, row, hidden) {
    const token = this.tokenAt(column, row)
    if (!token || this.tokenStartsHidden(column, row) === hidden) return false

    token.hidden = hidden
    return true
  }

  removeTokenAt(column, row) {
    const token = this.tokenAt(column, row)
    if (!token) return false

    this.tokens = this.tokens.filter((candidate) => candidate !== token)
    return true
  }

  isBlocked(column, row) {
    return this.blocked.has(cellKey(column, row))
  }

  // true when the cell changed. Not under a token: it would stand where no token stands
  block(column, row) {
    if (this.isBlocked(column, row) || this.tokenAt(column, row)) return false

    this.blocked.add(cellKey(column, row))
    return true
  }

  unblock(column, row) {
    return this.blocked.delete(cellKey(column, row))
  }

  isSideBlocked(side) {
    return this.blockedSides.has(keyOfSide(side))
  }

  blockSide(side) {
    if (this.isSideBlocked(side)) return false

    this.blockedSides.add(keyOfSide(side))
    return true
  }

  unblockSide(side) {
    return this.blockedSides.delete(keyOfSide(side))
  }

  // true when the cell changed
  paintFloor(column, row, floorKey) {
    const key = cellKey(column, row)
    if (this.floors.get(key) === floorKey) return false

    this.floors.set(key, floorKey)
    return true
  }

  // A wall stands between two floors; a door also between a floor and the empty ground (the way in)
  mayHoldEdge(side, edgeKey) {
    const firstHasFloor = this.floors.has(cellKey(side.column, side.row))
    const secondHasFloor = this.floors.has(cellKey(side.neighbourColumn, side.neighbourRow))
    if (firstHasFloor && secondHasFloor) return true

    return edgeKey === doorKey && firstHasFloor !== secondHasFloor
  }

  hasEdge(side, edgeKey) {
    return this.edges.get(keyOfSide(side)) === edgeKey
  }

  putEdge(side, edgeKey) {
    if (this.hasEdge(side, edgeKey)) return false

    this.edges.set(keyOfSide(side), edgeKey)
    return true
  }

  removeEdge(side) {
    return this.edges.delete(keyOfSide(side))
  }

  // A token on the cell first, then an event, then an object, then the wall of a side close to the pointer, then the floor. true when
  // something went
  erase(side) {
    if (this.removeTokenAt(side.column, side.row)) return true
    if (this.removeEventAt(side.column, side.row)) return true
    if (this.removeObjectAt(side.column, side.row)) return true
    if (side.distance < eraserReach && this.removeEdge(side)) return true

    return this.floors.delete(cellKey(side.column, side.row))
  }

  // Everything on a cell, taken by the eraser with a brush larger than a cell: its token, its event, its object, the
  // walls and doors of its four sides, its floor. true when something went
  eraseCell(column, row) {
    const cell = cellKey(column, row)
    const sidesOfCell = [...this.edges.keys()].filter((key) => key.split("|").includes(cell))
    sidesOfCell.forEach((key) => this.edges.delete(key))
    const taken = [this.removeTokenAt(column, row), this.removeEventAt(column, row), this.removeObjectAt(column, row),
                   this.floors.delete(cell)]
    return sidesOfCell.length > 0 || taken.some(Boolean)
  }

  // The cells of an object once turned: [[column, row], ...]
  cellsOf({ key, column, row, rotation }) {
    const [columns, rows] = footprintSize(objectOf(key), rotation)
    const cells = []
    for (let columnOffset = 0; columnOffset < columns; columnOffset++) {
      for (let rowOffset = 0; rowOffset < rows; rowOffset++) cells.push([column + columnOffset, row + rowOffset])
    }
    return cells
  }

  objectAt(column, row) {
    return this.objects.find((placedObject) => this.cellsOf(placedObject).some(([cellColumn, cellRow]) => (
      cellColumn === column && cellRow === row
    )))
  }

  // Every cell inside the grid, on a floor, free (an object being turned does not stand in its own way)
  mayPlace(placedObject, ignoredObject = null) {
    return this.cellsOf(placedObject).every(([column, row]) => {
      const objectThere = this.objectAt(column, row)
      return this.grid.inside(column, row) && this.floors.has(cellKey(column, row)) &&
        (!objectThere || objectThere === ignoredObject)
    })
  }

  placeObject(placedObject) {
    if (!this.mayPlace(placedObject)) return false

    this.objects.push(placedObject)
    return true
  }

  removeObjectAt(column, row) {
    const placedObject = this.objectAt(column, row)
    if (!placedObject) return false

    this.objects = this.objects.filter((candidate) => candidate !== placedObject)
    return true
  }

  // The next quarter turn that fits, like the prototype; nothing when none does
  turnObjectAt(column, row) {
    const placedObject = this.objectAt(column, row)
    if (!placedObject) return false

    for (let turn = 1; turn <= 3; turn++) {
      const turned = { ...placedObject, rotation: (placedObject.rotation + turn) % 4 }
      if (!this.mayPlace(turned, placedObject)) continue

      placedObject.rotation = turned.rotation
      return true
    }
    return false
  }

  // What is on top is taken first (Julien's request: an object is moved rather than put again; taken back in hand by one
  // click since Anthony's request of 5 December)
  draggableAt(column, row) {
    const token = this.tokenAt(column, row)
    if (token) return { dragged: token, kind: "token" }
    const mapEvent = this.eventAt(column, row)
    if (mapEvent) return { dragged: mapEvent, kind: "event" }
    const placedObject = !this.isPicture() && this.objectAt(column, row)
    return placedObject ? { dragged: placedObject, kind: "object" } : null
  }

  // A token or an event dragged. An object is not dragged: one click takes it back in hand (map_editor/carried_object.js)
  mayMove({ kind }, column, row) {
    if (kind === "token") return this.mayHoldToken(column, row)
    return kind === "event" && this.grid.inside(column, row) && !this.eventAt(column, row)
  }
}

const keyOfSide = ({ column, row, neighbourColumn, neighbourRow }) => {
  return sideKey([column, row], [neighbourColumn, neighbourRow])
}

// Half of the cells added before the drawing; an odd one alternates sides, so that « + » then « − » comes back the same
const centeringShift = (oldSize, newSize) => {
  const change = newSize - oldSize
  if (change >= 0) return Math.floor((change + (oldSize % 2 === 0 ? 1 : 0)) / 2)

  return -Math.floor((-change + (oldSize % 2 === 1 ? 1 : 0)) / 2)
}
