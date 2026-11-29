// « Retirer objet »: takes away the object of the cell, or those of each cell of a brush larger than a cell
import { brushCells, changeEachCell } from "map_editor/brush"
import { allowedMark, refusedMark } from "map_editor/palette"

export default {
  kind: "remover",

  apply(side, { layout, grid, brushSize }) {
    if (brushSize === 1) return layout.removeObjectAt(side.column, side.row)

    return changeEachCell(brushCells(grid, side, brushSize), (column, row) => layout.removeObjectAt(column, row))
  },

  // In red what it takes away: the cells of the object aimed at, or the square of the brush
  mark(side, { layout, grid, brushSize }, marks) {
    if (brushSize > 1) return marks.cells(brushCells(grid, side, brushSize), refusedMark)

    const objectThere = layout.objectAt(side.column, side.row)
    if (objectThere) return marks.cells(layout.cellsOf(objectThere), refusedMark)

    marks.cells([[side.column, side.row]], allowedMark)
  }
}
