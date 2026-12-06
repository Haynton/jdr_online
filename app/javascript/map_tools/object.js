// An object (map_objects), in the direction chosen (rotation). On an object put, the first cell of the stroke turns it.
// A small object is put on every cell of the stroke, a large one only where the stroke starts. An object taken back in
// hand (map_editor/carried_object.js, carried) is put once, where the stroke starts, and never turns another one
import { allowedMark, refusedMark } from "map_editor/palette"
import { objectOf } from "map_objects"

export default {
  kind: "object",

  apply(side, { layout, tool, rotation }, isFirstCell) {
    if (layout.objectAt(side.column, side.row)) {
      return isFirstCell && !tool.carried && layout.turnObjectAt(side.column, side.row)
    }

    const mapObject = objectOf(tool.key)
    if (!isFirstCell && (tool.carried || mapObject.width > 1 || mapObject.height > 1)) return false

    return layout.placeObject({ key: tool.key, column: side.column, row: side.row, rotation })
  },

  // On an object put: its cells. Elsewhere, the object to put, faded, on its cells; red where it cannot stand
  mark(side, { layout, grid, tool, rotation }, marks) {
    const objectThere = layout.objectAt(side.column, side.row)
    if (objectThere && !tool.carried) return marks.cells(layout.cellsOf(objectThere), allowedMark)

    const placedObject = { key: tool.key, column: side.column, row: side.row, rotation }
    const mayPlace = layout.mayPlace(placedObject)
    marks.cells(layout.cellsOf(placedObject).filter(([column, row]) => grid.inside(column, row)),
                mayPlace ? allowedMark : refusedMark)
    if (mayPlace) marks.object(placedObject)
  }
}
