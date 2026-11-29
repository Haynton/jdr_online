// Under the pointer of a token or a creature: red where a token cannot stand; a token there is taken away
import { allowedMark, refusedMark } from "map_editor/palette"

export function markToken({ column, row }, { layout }, marks) {
  const isAllowed = Boolean(layout.tokenAt(column, row)) || layout.mayHoldToken(column, row)
  marks.cells([[column, row]], isAllowed ? allowedMark : refusedMark)
}
