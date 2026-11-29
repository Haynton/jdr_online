// The eraser: a token, an event, an object, the wall of a side close to the pointer, or the floor of the cell
// (MapLayout#erase); with a brush larger than a cell, everything on each cell of the square (MapLayout#eraseCell)
import { brushCells, changeEachCell } from "map_editor/brush"
import { allowedMark, refusedMark } from "map_editor/palette"

export default {
  kind: "eraser",

  apply(side, { layout, grid, brushSize }) {
    if (brushSize === 1) return layout.erase(side)

    return changeEachCell(brushCells(grid, side, brushSize), (column, row) => layout.eraseCell(column, row))
  },

  mark(side, { grid, brushSize }, marks) {
    if (brushSize > 1) return marks.cells(brushCells(grid, side, brushSize), refusedMark)

    marks.cells([[side.column, side.row]], allowedMark)
  }
}
