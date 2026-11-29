// A wall or a door (map_edges), on the side aimed at: the first side of the stroke says whether the stroke puts that
// wall, or takes it away from the sides that hold it already. Never on the edge of the grid: the cell across it is
// outside, and the server would refuse the drawing
import { allowedMark, refusedMark } from "map_editor/palette"

export default {
  kind: "edge",

  apply(side, context) {
    const { layout, tool, stroke } = context
    if (!mayHoldEdge(side, context)) return false

    stroke.removing ??= layout.hasEdge(side, tool.key)
    return stroke.removing ? layout.removeEdge(side) : layout.putEdge(side, tool.key)
  },

  mark(side, context, marks) {
    marks.side(side, mayHoldEdge(side, context) ? allowedMark : refusedMark)
  }
}

function mayHoldEdge(side, { layout, grid, tool }) {
  return grid.inside(side.neighbourColumn, side.neighbourRow) && layout.mayHoldEdge(side, tool.key)
}
