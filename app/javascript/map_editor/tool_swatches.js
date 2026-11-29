// The small picture of a tool of the map editor in its tile (map_templates/_tool): a sample of its floor, its wall or
// door, its object, the token of a character, the mark of an event. Shared by the map editor and the map editor of
// the game room. characters: { id => { name, kind } }, the characters of the tokens of the table
import { drawFloorSample } from "map_editor/floor_sample"
import { drawToken } from "map_editor/token_renderer"
import { drawEventMark } from "map_editor/event_renderer"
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
  }
}

export function drawToolSwatch(swatch, characters = {}) {
  swatch.replaceChildren()
  swatchesByKind[swatch.dataset.toolKind](swatch, swatch.dataset.toolKey, characters)
}
