// The small picture of a tool of the map editor in its tile (map_templates/_tool): a sample of its floor, its wall or
// door, its object, the token of a character, the mark of an event. Shared by the map editor and the map editor of
// the game room. characters: { id => { name, kind } }, the characters of the tokens of the table
import { drawFloorSample } from "map_editor/floor_sample"
import { drawToken } from "map_editor/token_renderer"
import { drawEventMark } from "map_editor/event_renderer"
import { renderBlockedCells, renderBlockedSides } from "map_editor/blocked_renderer"
import { drawSwatchTile } from "map_editor/swatch"
import { createSvgElement } from "map_editor/svg"
import { edgeOf } from "map_edges"
import { drawObjectSwatch } from "map_objects"

const swatchesByKind = {
  floor: (swatch, key) => drawFloorSample(swatch, key),
  edge: (swatch, key) => edgeOf(key).drawSwatch(swatch),
  object: (swatch, key) => drawObjectSwatch(swatch, key),
  token: (swatch, key, characters) => {
    swatch.setAttribute("viewBox", "0 0 24 24")
    drawToken(swatch, 12, 12, characters[key] ?? { name: swatch.dataset.toolName, kind: "monster" })
  },
  creature: (swatch) => {
    swatch.setAttribute("viewBox", "0 0 24 24")
    drawToken(swatch, 12, 12, { name: swatch.dataset.toolName, kind: "monster" })
  },
  event: (swatch) => {
    swatch.setAttribute("viewBox", "0 0 24 24")
    drawEventMark(swatch, 12, 12, 10)
  },
  // On the paper of the map, as the walls show: one cell of 24 units in the middle, then the side between two cells
  blocker: (swatch) => {
    drawSwatchTile(swatch)
    renderBlockedCells(createSvgElement("g", { transform: "translate(4 4)" }, swatch), new Set(["0,0"]))
  },
  side_blocker: (swatch) => {
    drawSwatchTile(swatch)
    renderBlockedSides(createSvgElement("g", { transform: "translate(-8 4)" }, swatch), new Set(["0,0|1,0"]))
  }
}

export const drawToolSwatch = (swatch, characters = {}) => {
  swatch.replaceChildren()
  swatchesByKind[swatch.dataset.toolKind](swatch, swatch.dataset.toolKey, characters)
}
