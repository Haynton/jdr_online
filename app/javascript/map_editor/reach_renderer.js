// The cells a player's token can still reach on its turn, while it is dragged (decision of 4 December): the rest of
// the map darkened, the edge of the reach in a thin gold line. The map does not follow the theme: one colour
import { cellSize, cellKey, cellPosition } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { shadow, reachEdge } from "map_editor/palette"

const veilOpacity = 0.45
const indicativeVeilOpacity = 0.25
const sideOffsets = [[1, 0], [-1, 0], [0, 1], [0, -1]]

// reach: the cells reached, { "3,4" => 2 } (board_moves.js reachableCells); size: [columns, rows]; indicative: one turn
// of a speed out of the turns, lighter and its edge in dashes, a limit it does not set
export const renderReachVeil = (mapElement, reach, [columns, rows], { indicative = false } = {}) => {
  const layer = createSvgElement("g", { "data-reach-veil": "", "pointer-events": "none" })
  if (indicative) layer.setAttribute("data-indicative", "")
  let veil = `M0 0 h${columns * cellSize} v${rows * cellSize} h${-columns * cellSize} Z `
  let edge = ""
  reach.forEach((_cost, key) => {
    const [column, row] = cellPosition(key)
    veil += `M${column * cellSize} ${row * cellSize} h${cellSize} v${cellSize} h${-cellSize} Z `
    edge += outerSides(column, row, reach)
  })
  createSvgElement("path", { d: veil, fill: shadow, "fill-opacity": indicative ? indicativeVeilOpacity : veilOpacity,
                             "fill-rule": "evenodd" }, layer)
  createSvgElement("path", { d: edge, fill: "none", stroke: reachEdge, "stroke-width": 1.5, "stroke-linecap": "round",
                             "stroke-dasharray": indicative ? "3 2" : "none" }, layer)
  mapElement.querySelector("[data-board-tokens-layer]").before(layer)
  return layer
}

// The sides of a cell reached whose neighbour is not
const outerSides = (column, row, reach) => {
  const [left, top] = [column * cellSize, row * cellSize]
  return sideOffsets
    .filter(([columnOffset, rowOffset]) => !reach.has(cellKey(column + columnOffset, row + rowOffset)))
    .map(([columnOffset, rowOffset]) => sidePath(left, top, columnOffset, rowOffset))
    .join(" ")
}

const sidePath = (left, top, columnOffset, rowOffset) => {
  if (columnOffset === 1) return `M${left + cellSize} ${top} v${cellSize}`
  if (columnOffset === -1) return `M${left} ${top} v${cellSize}`
  if (rowOffset === 1) return `M${left} ${top + cellSize} h${cellSize}`
  return `M${left} ${top} h${cellSize}`
}
