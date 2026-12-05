// The token of a character of the table, a map of a table only: a stroke that starts on a token takes tokens away,
// otherwise it puts it on the cell: a character has one token a map (one creature, one sheet: docs/fiches-creatures.md),
// put elsewhere it moves there
import { markToken } from "map_tools/token_marks"

export default {
  kind: "token",
  worksOnPicture: true,

  apply({ column, row }, { layout, tool, stroke, tokenCharacters }) {
    stroke.removing ??= Boolean(layout.tokenAt(column, row))
    if (stroke.removing) return layout.removeTokenAt(column, row)

    const characterId = Number(tool.key)
    return layout.placeSingleToken(characterId, column, row, tokenCharacters[characterId]?.kind === "pc")
  },

  mark: markToken
}
