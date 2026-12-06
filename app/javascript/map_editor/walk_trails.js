// The last walk of each player's token on the board of the game master (Anthony's bug 9 of 6 December): a faded token
// on its starting cell, the way it walked in dashes, and the distance over its cell, until its next move
// (BoardToken#last_walk). Under the tokens, taking no pointer
import { cellSize } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { drawToken } from "map_editor/token_renderer"
import { ink, paper } from "map_editor/palette"

const ghostOpacity = 0.35
const trailWidth = cellSize * 0.07
const bubbleFontSize = 5.5
const bubbleHeight = 8
// A width per letter wide enough for Inter in bold at bubbleFontSize
const bubbleLetterWidth = 3.4

// distanceText: the cost in cells written as the template measures it (« 9 m »)
export const renderWalkTrails = (layer, tokens, distanceText) => {
  layer.querySelector("[data-walk-trails]")?.remove()
  const walked = tokens.filter((token) => token.walk && token.walk_cost != null)
  if (walked.length === 0) return

  const trails = createSvgElement("g", { "data-walk-trails": "", "pointer-events": "none" })
  layer.prepend(trails)
  walked.forEach((token) => drawTrail(trails, token, distanceText(token.walk_cost)))
}

const drawTrail = (trails, token, distance) => {
  const centers = token.walk.map(centerOf)
  const [startX, startY] = centers[0]
  drawToken(createSvgElement("g", { opacity: ghostOpacity }, trails), startX, startY, token)
  createSvgElement("polyline", { points: centers.map((center) => center.join(",")).join(" "), fill: "none",
                                 stroke: ink, "stroke-width": trailWidth, opacity: 0.6,
                                 "stroke-dasharray": `${trailWidth * 3} ${trailWidth * 2}`,
                                 "stroke-linecap": "round", "stroke-linejoin": "round" }, trails)
  drawDistance(trails, centers.at(-1), distance)
}

// Over the cell it stopped on, clear of the token
const drawDistance = (trails, [centerX, centerY], distance) => {
  const width = distance.length * bubbleLetterWidth + 4
  const top = centerY - cellSize / 2 - bubbleHeight
  createSvgElement("rect", { x: centerX - width / 2, y: top, width, height: bubbleHeight, rx: bubbleHeight / 2,
                             fill: ink, opacity: 0.85 }, trails)
  const label = createSvgElement("text", { x: centerX, y: top + bubbleHeight / 2, "text-anchor": "middle",
                                           "dominant-baseline": "central", fill: paper, "font-size": bubbleFontSize,
                                           "font-weight": 700, "font-family": "Inter, sans-serif" }, trails)
  label.textContent = distance
}

const centerOf = ([column, row]) => {
  return [(column + 0.5) * cellSize, (row + 0.5) * cellSize]
}
