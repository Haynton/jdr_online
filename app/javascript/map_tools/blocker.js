// « Zones bloquantes », a map of a table only, drawn or on a picture: paints the cells no token stands on, with the
// brush. The first cell of the stroke (the one aimed at) says whether it paints them, or takes them away
import { brushCells, changeEachCell } from "map_editor/brush"
import { allowedMark } from "map_editor/palette"

export default {
  kind: "blocker",
  worksOnPicture: true,

  apply(side, { layout, grid, stroke, brushSize }) {
    stroke.removing ??= layout.isBlocked(side.column, side.row)
    return changeEachCell(brushCells(grid, side, brushSize), (column, row) => {
      return stroke.removing ? layout.unblock(column, row) : layout.block(column, row)
    })
  },

  mark(side, { grid, brushSize }, marks) {
    marks.cells(brushCells(grid, side, brushSize), allowedMark)
  }
}
