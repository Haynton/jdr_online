// The marks of « Attaquer » over the tokens of the board (decision of Anthony, 4 December, as in the mock-up
// turn-actions.html): a gold ring in dashes around each creature the weapon chosen reaches, a red ring around the one
// chosen and a line to it from the attacker. Drawn over the tokens, taking no pointer: a click still reaches the token.
// calling: the creatures « Agir » offers while a player plays, their rings breathing as in turn-bottom.html (can-react)
import { cellSize } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { allowedMark, refusedMark } from "map_editor/palette"

const ringRadius = cellSize * 0.5
const ringWidth = cellSize * 0.06
const callingStretch = cellSize * 0.07

// aim: { attacker, reachable: [ids], chosen: id or null }; tokens: those drawn on the board
export const renderAimMarks = (layer, tokens, aim) => {
  layer.querySelector("[data-aim-marks]")?.remove()
  if (!aim || aim.reachable.length === 0) return

  const marks = createSvgElement("g", { "data-aim-marks": "", "data-attacker": aim.attacker ?? "", "pointer-events": "none" },
                                  layer)
  const centers = new Map(tokens.map((token) => [token.id, centerOf(token)]))
  drawAimLine(marks, centers.get(aim.attacker), centers.get(aim.chosen))
  aim.reachable.forEach((id) => drawRing(marks, centers.get(id), id === aim.chosen, aim.calling))
}

const centerOf = ({ column, row }) => {
  return [(column + 0.5) * cellSize, (row + 0.5) * cellSize]
}

const drawRing = (marks, center, chosen, calling) => {
  if (!center) return

  const [cx, cy] = center
  const ring = createSvgElement("circle", { cx, cy, r: ringRadius, fill: "none", stroke: chosen ? refusedMark : allowedMark,
                                            "stroke-width": chosen ? ringWidth * 1.5 : ringWidth,
                                            "stroke-dasharray": chosen ? "none" : `${ringWidth * 2} ${ringWidth * 1.5}` }, marks)
  if (calling && !window.matchMedia("(prefers-reduced-motion: reduce)").matches) breathe(ring)
}

const breathe = (ring) => {
  createSvgElement("animate", { attributeName: "r", values: `${ringRadius};${ringRadius + callingStretch};${ringRadius}`,
                                dur: "1.2s", repeatCount: "indefinite", calcMode: "spline",
                                keySplines: "0.42 0 0.58 1;0.42 0 0.58 1" }, ring)
}

const drawAimLine = (marks, from, to) => {
  if (!from || !to) return

  createSvgElement("line", { x1: from[0], y1: from[1], x2: to[0], y2: to[1], stroke: refusedMark,
                             "stroke-width": ringWidth, "stroke-dasharray": `${ringWidth * 3} ${ringWidth * 2}`,
                             "stroke-linecap": "round", opacity: 0.8 }, marks)
}
