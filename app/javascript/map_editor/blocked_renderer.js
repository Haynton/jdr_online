// What stops a token, drawn over the map for the game master only: the zones painted in red, hatched so that they show
// on any floor and any picture; while they are painted, what blocks by itself too (map_editor/passage.js)
import { cellSize, cellPosition } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { refusedMark } from "map_editor/palette"

// Three lines across a cell
const hatchingCount = 3

export const renderBlockedCells = (group, blockedCells) => {
  if (blockedCells.size === 0) return

  let veil = ""
  let hatching = ""
  blockedCells.forEach((key) => {
    const [column, row] = cellPosition(key)
    const [left, top] = [column * cellSize, row * cellSize]
    veil += `M${left} ${top} h${cellSize} v${cellSize} h${-cellSize} Z `
    hatching += cellHatching(left, top)
  })
  const layer = createSvgElement("g", { "pointer-events": "none" }, group)
  createSvgElement("path", { d: veil, fill: refusedMark, "fill-opacity": 0.22, stroke: refusedMark,
                             "stroke-width": 1, "stroke-opacity": 0.6 }, layer)
  createSvgElement("path", { d: hatching, fill: "none", stroke: refusedMark, "stroke-width": 1.2,
                             "stroke-opacity": 0.55, "stroke-linecap": "round" }, layer)
}

// grid: to find the ends of a side. A side is { column, row, sideIndex }
export const renderNaturalBlocks = (group, grid, { emptyCells, sides }) => {
  const layer = createSvgElement("g", { "pointer-events": "none" }, group)
  let veil = ""
  emptyCells.forEach(([column, row]) => {
    veil += `M${column * cellSize} ${row * cellSize} h${cellSize} v${cellSize} h${-cellSize} Z `
  })
  if (veil) createSvgElement("path", { d: veil, fill: refusedMark, "fill-opacity": 0.1 }, layer)

  let walls = ""
  sides.forEach(({ column, row, sideIndex }) => {
    const { start, end } = grid.side(column, row, sideIndex)
    walls += `M${start[0]} ${start[1]} L${end[0]} ${end[1]} `
  })
  if (walls) {
    createSvgElement("path", { d: walls, fill: "none", stroke: refusedMark, "stroke-width": 3, "stroke-opacity": 0.75,
                               "stroke-linecap": "round" }, layer)
  }
}

// A side "column,row|column,row" is drawn on the line between its two cells, dashed to tell it from a drawn wall
export const renderBlockedSides = (group, blockedSides) => {
  if (blockedSides.size === 0) return

  const lines = [...blockedSides].map((key) => sideLine(key.split("|").map(cellPosition))).join(" ")
  createSvgElement("path", { d: lines, fill: "none", stroke: refusedMark, "stroke-width": 3, "stroke-opacity": 0.85,
                             "stroke-dasharray": "5 3", "pointer-events": "none" }, group)
}

const sideLine = ([[firstColumn, firstRow], [secondColumn, secondRow]]) => {
  const [column, row] = [Math.max(firstColumn, secondColumn), Math.max(firstRow, secondRow)]
  if (firstRow === secondRow) return `M${column * cellSize} ${row * cellSize} v${cellSize}`

  return `M${column * cellSize} ${row * cellSize} h${cellSize}`
}

// Lines from the bottom left to the top right, each one inside the cell
const cellHatching = (left, top) => {
  const step = (cellSize * 2) / (hatchingCount + 1)
  let path = ""
  for (let line = 1; line <= hatchingCount; line++) {
    const reach = step * line
    const start = [left + Math.max(0, reach - cellSize), top + Math.min(cellSize, reach)]
    const end = [left + Math.min(cellSize, reach), top + Math.max(0, reach - cellSize)]
    path += `M${start[0]} ${start[1]} L${end[0]} ${end[1]} `
  }
  return path
}
