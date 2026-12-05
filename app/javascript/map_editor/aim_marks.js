// The marks of « Attaquer » over the tokens of the board (decision of Anthony, 4 December, as in the mock-up
// turn-actions.html): a gold ring in dashes around each creature the weapon chosen reaches, a red ring around the one
// chosen and a line to it from the attacker. Drawn over the tokens, taking no pointer: a click still reaches the token
import { cellSize } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { allowedMark, refusedMark } from "map_editor/palette"

const ringRadius = cellSize * 0.5
const ringWidth = cellSize * 0.06

// aim: { attacker, reachable: [ids], chosen: id or null }; tokens: those drawn on the board
export const renderAimMarks = (layer, tokens, aim) => {
  layer.querySelector("[data-aim-marks]")?.remove()
  if (!aim || aim.reachable.length === 0) return

  const marks = createSvgElement("g", { "data-aim-marks": "", "pointer-events": "none" }, layer)
  const centers = new Map(tokens.map((token) => [token.id, centerOf(token)]))
  drawAimLine(marks, centers.get(aim.attacker), centers.get(aim.chosen))
  aim.reachable.forEach((id) => drawRing(marks, centers.get(id), id === aim.chosen))
}

const centerOf = ({ column, row }) => {
  return [(column + 0.5) * cellSize, (row + 0.5) * cellSize]
}

const drawRing = (marks, center, chosen) => {
  if (!center) return

  const [cx, cy] = center
  createSvgElement("circle", { cx, cy, r: ringRadius, fill: "none", stroke: chosen ? refusedMark : allowedMark,
                               "stroke-width": chosen ? ringWidth * 1.5 : ringWidth,
                               "stroke-dasharray": chosen ? "none" : `${ringWidth * 2} ${ringWidth * 1.5}` }, marks)
}

const drawAimLine = (marks, from, to) => {
  if (!from || !to) return

  createSvgElement("line", { x1: from[0], y1: from[1], x2: to[0], y2: to[1], stroke: refusedMark,
                             "stroke-width": ringWidth, "stroke-dasharray": `${ringWidth * 3} ${ringWidth * 2}`,
                             "stroke-linecap": "round", opacity: 0.8 }, marks)
}
