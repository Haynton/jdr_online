// A floor (map_floors): paints each cell of the brush
import { brushCells } from "map_editor/brush"
import { allowedMark } from "map_editor/palette"

export default {
  kind: "floor",

  apply(side, { layout, grid, tool, brushSize }) {
    const paintedCells = brushCells(grid, side, brushSize)
      .filter(([column, row]) => layout.paintFloor(column, row, tool.key))
    return paintedCells.length > 0
  },

  mark(side, { grid, brushSize }, marks) {
    marks.cells(brushCells(grid, side, brushSize), allowedMark)
  }
}
