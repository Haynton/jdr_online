// The moves of a token dragged on the board (decisions of 27 November and 3 December): one step to one of the eight
// cells around, never into a blocked cell nor across a blocked side. A diagonal step with both ways around its corner
// free costs 1 and 2 in turn (every second diagonal costs 2); around the corner of a wall it costs 2 and the next
// diagonal costs 1; refused when neither way is free. Twin of MapPassage::Steps (step, path_cost): changing one is
// changing the other. A passage of null lets every step through (the game master), diagonals still alternating

const cornerDiagonalCost = 2
const stepOffsets = [-1, 0, 1].flatMap((column) => [-1, 0, 1].map((row) => [column, row]))
  .filter(([column, row]) => column !== 0 || row !== 0)

// blockedCells: [[column, row]], blockedSides: ["3,4|4,4"], as the server gives them (MapPassage)
export function passageOf(blockedCells, blockedSides) {
  return { blockedCells: new Set(blockedCells.map((cell) => cell.join(","))), blockedSides: new Set(blockedSides) }
}

// One step to a neighbouring cell: { cost, nextDiagonalDoubled }, null when it is refused
export function stepOf(from, to, passage, nextDiagonalDoubled = false) {
  if (passage?.blockedCells.has(to.join(","))) return null
  if (from[0] === to[0] || from[1] === to[1]) {
    return !passage || sideOpen(from, to, passage) ? { cost: 1, nextDiagonalDoubled } : null
  }

  const openWays = passage ? cornersOf(from, to).filter((corner) => wayAroundOpen(from, corner, to, passage)).length : 2
  if (openWays === 0) return null
  if (openWays === 1) return { cost: cornerDiagonalCost, nextDiagonalDoubled: false }
  return { cost: nextDiagonalDoubled ? 2 : 1, nextDiagonalDoubled: !nextDiagonalDoubled }
}

export function stepCost(from, to, passage, nextDiagonalDoubled = false) {
  return stepOf(from, to, passage, nextDiagonalDoubled)?.cost ?? null
}

// Where the token gets to, walking from the cell it is on towards the pointer one step at a time, never jumping: a
// diagonal step first, else the straight step along the longer way to go, else the other one; it stops where no step
// brings it closer (a wall stops it, in both directions). Each step brings it closer: the walk always ends
// reachable(cell): false stops the walk before that cell (what is left of the moves of a player on its turn)
export function walkTowards(cell, target, passage, reachable = () => true) {
  let current = cell
  let next = closerStep(current, target, passage, reachable)
  while (next) {
    current = next
    next = closerStep(current, target, passage, reachable)
  }
  return current
}

function closerStep(cell, target, passage, reachable) {
  const columnStep = Math.sign(target[0] - cell[0])
  const rowStep = Math.sign(target[1] - cell[1])
  const alongColumns = Math.abs(target[0] - cell[0]) >= Math.abs(target[1] - cell[1])
  const straightSteps = alongColumns ? [[columnStep, 0], [0, rowStep]] : [[0, rowStep], [columnStep, 0]]
  return [[columnStep, rowStep], ...straightSteps]
    .filter(([columnOffset, rowOffset]) => columnOffset !== 0 || rowOffset !== 0)
    .map(([columnOffset, rowOffset]) => [cell[0] + columnOffset, cell[1] + rowOffset])
    .find((neighbour) => stepCost(cell, neighbour, passage) !== null && reachable(neighbour))
}

// The cost of the cheapest way from a cell to another, as the server counts it, null when no way leads there.
// size: [columns, rows]
export function pathCost(from, to, passage, size, nextDiagonalDoubled = false) {
  if (!passage) return openGroundCost(from, to, nextDiagonalDoubled)

  for (const { cell, cost } of cheapestWays(from, passage, size, nextDiagonalDoubled)) {
    if (sameCell(cell, to)) return cost
  }
  return null
}

// The cells a token reaches for maxCost at most, with the cost of their cheapest way: { "3,4" => 2 }
// (what is left of the moves of a player on its turn, darkened around while dragging)
export function reachableCells(from, passage, size, maxCost, nextDiagonalDoubled = false) {
  const reach = new Map()
  for (const { cell, cost } of cheapestWays(from, passage, size, nextDiagonalDoubled)) {
    if (cost > maxCost) break

    const key = cell.join(",")
    if (!reach.has(key)) reach.set(key, cost)
  }
  return reach
}

// The cells from the cheapest to the dearest: a cell comes twice at most, once for each turn of the diagonals
function* cheapestWays(from, passage, size, nextDiagonalDoubled) {
  const start = stateOf(from, nextDiagonalDoubled)
  const bestCosts = new Map([[start.key, 0]])
  const statesByCost = [[start]]
  for (let cost = 0; cost < statesByCost.length; cost += 1) {
    for (const state of statesByCost[cost] ?? []) {
      if (bestCosts.get(state.key) !== cost) continue

      yield { cell: state.cell, cost }
      reachNeighbours(state, cost, { passage, size, bestCosts, statesByCost })
    }
  }
}

// Nothing in the way: as many steps as the longer side, plus one for every second diagonal
function openGroundCost(from, to, nextDiagonalDoubled) {
  const columns = Math.abs(to[0] - from[0])
  const rows = Math.abs(to[1] - from[1])
  const diagonals = Math.min(columns, rows)
  return Math.max(columns, rows) + Math.floor((diagonals + (nextDiagonalDoubled ? 1 : 0)) / 2)
}

function reachNeighbours({ cell, nextDiagonalDoubled }, cost, { passage, size, bestCosts, statesByCost }) {
  stepOffsets.forEach(([columnOffset, rowOffset]) => {
    const neighbour = [cell[0] + columnOffset, cell[1] + rowOffset]
    if (!inside(neighbour, size)) return

    const step = stepOf(cell, neighbour, passage, nextDiagonalDoubled)
    if (!step) return

    const reached = cost + step.cost
    const state = stateOf(neighbour, step.nextDiagonalDoubled)
    if ((bestCosts.get(state.key) ?? Infinity) <= reached) return

    bestCosts.set(state.key, reached)
    statesByCost[reached] ??= []
    statesByCost[reached].push(state)
  })
}

function stateOf(cell, nextDiagonalDoubled) {
  return { cell, nextDiagonalDoubled, key: `${cell.join(",")}|${nextDiagonalDoubled}` }
}

function cornersOf(from, to) {
  return [[to[0], from[1]], [from[0], to[1]]]
}

function inside([column, row], [columns, rows]) {
  return column >= 0 && row >= 0 && column < columns && row < rows
}

export function sameCell(cell, other) {
  return cell[0] === other[0] && cell[1] === other[1]
}

function wayAroundOpen(from, corner, to, passage) {
  return !passage.blockedCells.has(corner.join(",")) && sideOpen(from, corner, passage) &&
    sideOpen(corner, to, passage)
}

// Written like the edges of the layout: the two cells, sorted as texts
function sideOpen(cell, neighbour, passage) {
  return !passage.blockedSides.has([cell.join(","), neighbour.join(",")].sort().join("|"))
}
