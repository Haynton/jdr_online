// The token of a character of the table, a map of a table only: a stroke that starts on a token takes tokens away,
// otherwise it puts one on each free cell (a band); a player character has one, put elsewhere it moves there
import { markToken } from "map_tools/token_marks"

export default {
  kind: "token",
  worksOnPicture: true,

  apply({ column, row }, { layout, tool, stroke, tokenCharacters }) {
    stroke.removing ??= Boolean(layout.tokenAt(column, row))
    if (stroke.removing) return layout.removeTokenAt(column, row)

    const characterId = Number(tool.key)
    if (tokenCharacters[characterId]?.kind === "pc") return layout.placePlayerToken(characterId, column, row)

    return layout.placeToken(characterId, column, row)
  },

  mark: markToken
}
