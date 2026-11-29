// What a tool shows under the pointer before it acts (map_tools): its cells or its side dashed, in the gold of the
// light theme where it acts, in red where it takes away or cannot act, and the object to put, faded, on its cells.
// Drawn in a group of the board that holds only these marks
import { objectCenter, drawPlacedObject } from "map_editor/map_renderer"
import { createSvgElement, polygonPath, rounded } from "map_editor/svg"
import { objectOf } from "map_objects"

export function pointerMarks(group, grid) {
  return {
    cells(cells, color) {
      cells.forEach(([column, row]) => createSvgElement("path", {
        d: polygonPath(grid.corners(column, row)), fill: color, "fill-opacity": 0.12, stroke: color,
        "stroke-width": 1.5, "stroke-dasharray": "3 3"
      }, group))
    },

    side(side, color) {
      const { start, end } = grid.side(side.column, side.row, side.sideIndex)
      createSvgElement("line", { x1: rounded(start[0]), y1: rounded(start[1]), x2: rounded(end[0]), y2: rounded(end[1]),
                                 stroke: color, "stroke-width": 4, "stroke-opacity": 0.6, "stroke-linecap": "round" },
                       group)
    },

    object(placedObject) {
      const mapObject = objectOf(placedObject.key)
      const [centerX, centerY] = objectCenter(placedObject, mapObject)
      drawPlacedObject(createSvgElement("g", { opacity: 0.45 }, group), placedObject, mapObject, centerX, centerY)
    }
  }
}
