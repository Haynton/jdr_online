// An event of the game of the table (a trap), a map of a table only: one a cell, under a token or not. Like the
// tokens, a stroke that starts on an event takes events away, otherwise it puts one on each cell, hidden from the
// players at first
import { allowedMark, refusedMark } from "map_editor/palette"

export default {
  kind: "event",
  worksOnPicture: true,

  apply({ column, row }, { layout, tool, stroke }) {
    stroke.removing ??= Boolean(layout.eventAt(column, row))
    return stroke.removing ? layout.removeEventAt(column, row) : layout.placeEvent(tool.key, column, row)
  },

  mark({ column, row }, { layout }, marks) {
    marks.cells([[column, row]], layout.eventAt(column, row) ? refusedMark : allowedMark)
  }
}
