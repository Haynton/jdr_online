// A creature of the bestiary, a map of a table only: copied into the table by the server on the first cell of each
// stroke (copyCreature, given by the editor), then its token is put, each token a creature of its own; a stroke that
// starts on a token takes it away, like any token. Nothing changes until the copy comes back
import { markToken } from "map_tools/token_marks"

export default {
  kind: "creature",
  worksOnPicture: true,

  apply({ column, row }, { layout, tool, copyCreature }, isFirstCell) {
    if (!isFirstCell) return false
    if (layout.tokenAt(column, row)) return layout.removeTokenAt(column, row)
    if (!layout.mayHoldToken(column, row)) return false

    copyCreature(tool.key, column, row)
    return false
  },

  mark: markToken
}
