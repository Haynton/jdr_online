// The events put on the cells of a map of a table (a trap of the template, decision of 29 November): a diamond of rust
// with « ! » on its cell, a little larger than a token, so that it shows around a token standing on it. One hidden
// from the players is faded, with the mark of a hidden token (the game master sees it; a player only gets those shown)
import { cellSize } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { eventMark, ink, tokenLetters } from "map_editor/palette"
import { drawHiddenMark } from "map_editor/token_renderer"

const halfDiagonal = cellSize * 0.47
const hiddenEventOpacity = 0.5

export function renderEvents(group, events = []) {
  if (events.length === 0) return

  const layer = createSvgElement("g", { "pointer-events": "none" }, group)
  events.forEach((event) => {
    const centerX = (event.column + 0.5) * cellSize
    const centerY = (event.row + 0.5) * cellSize
    const hidden = event.hidden !== false
    drawEventMark(createSvgElement("g", { opacity: hidden ? hiddenEventOpacity : 1 }, layer), centerX, centerY)
    if (hidden) drawHiddenMark(layer, centerX + halfDiagonal * 0.55, centerY + halfDiagonal * 0.55)
  })
}

export function drawEventMark(group, centerX, centerY, size = halfDiagonal) {
  const points = [[centerX, centerY - size], [centerX + size, centerY], [centerX, centerY + size], [centerX - size, centerY]]
  createSvgElement("polygon", { points: points.map((point) => point.join(",")).join(" "), fill: ink, opacity: 0.2,
                                transform: "translate(0 1)" }, group)
  createSvgElement("polygon", { points: points.map((point) => point.join(",")).join(" "), fill: eventMark,
                                stroke: tokenLetters, "stroke-width": 0.9, "stroke-linejoin": "round" }, group)
  const sign = createSvgElement("text", { x: centerX, y: centerY, "text-anchor": "middle", "dominant-baseline": "central",
                                          fill: tokenLetters, "font-size": size * 0.95, "font-weight": 800,
                                          "font-family": "Inter, sans-serif" }, group)
  sign.textContent = "!"
}
