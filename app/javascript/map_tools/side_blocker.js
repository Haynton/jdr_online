// « Mur bloquant »: a side no token crosses, unseen by the players. The first side of the stroke says whether it puts
// them or takes them away
import { allowedMark, refusedMark } from "map_editor/palette"

const isInsideTheGrid = (side, { grid }) => grid.inside(side.neighbourColumn, side.neighbourRow)

const sideBlocker = {
  kind: "side_blocker",
  worksOnPicture: true,

  apply(side, context) {
    const { layout, stroke } = context
    if (!isInsideTheGrid(side, context)) return false

    stroke.removing ??= layout.isSideBlocked(side)
    return stroke.removing ? layout.unblockSide(side) : layout.blockSide(side)
  },

  mark(side, context, marks) {
    marks.side(side, isInsideTheGrid(side, context) ? allowedMark : refusedMark)
  }
}

export default sideBlocker
