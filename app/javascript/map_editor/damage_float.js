// Hit points lost, rising over a token and fading away (a trap on the board of the home page): red, edged with paper so
// that it reads over any floor; still, then gone, when the device asks for less motion
import { cellSize } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { damageNumber, paper } from "map_editor/palette"
import { motionReduced } from "map_editor/token_drag"

const riseDuration = 1600
const stillDuration = 1600
const riseHeight = cellSize * 0.9

export const floatDamage = (mapElement, [column, row], text) => {
  const label = createSvgElement("text", { x: (column + 0.5) * cellSize, y: row * cellSize, "text-anchor": "middle",
                                           fill: damageNumber, stroke: paper, "stroke-width": cellSize * 0.14,
                                           "stroke-linejoin": "round", "paint-order": "stroke",
                                           "font-size": cellSize * 0.6, "font-weight": 800,
                                           "font-family": "Inter, sans-serif", "pointer-events": "none" }, mapElement)
  label.textContent = text
  if (motionReduced()) return setTimeout(() => label.remove(), stillDuration)

  const rising = label.animate([
    { opacity: 0, transform: "translateY(0)" },
    { opacity: 1, transform: `translateY(${-riseHeight * 0.25}px)`, offset: 0.15 },
    { opacity: 1, offset: 0.65 },
    { opacity: 0, transform: `translateY(${-riseHeight}px)` }
  ], { duration: riseDuration, easing: "ease-out" })
  rising.finished.then(() => label.remove())
}
