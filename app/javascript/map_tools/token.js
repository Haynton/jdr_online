// The token of a character of the table, a map of a table only: a stroke that starts on a token takes tokens away,
// otherwise it puts one on each free cell (a band); a character one of a kind (a player character, a companion, a
// named NPC or enemy) has one, put elsewhere it moves there
import { markToken } from "map_tools/token_marks"

export default {
  kind: "token",
  worksOnPicture: true,

  apply({ column, row }, { layout, tool, stroke, tokenCharacters }) {
    stroke.removing ??= Boolean(layout.tokenAt(column, row))
    if (stroke.removing) return layout.removeTokenAt(column, row)

    const characterId = Number(tool.key)
    const character = tokenCharacters[characterId]
    if (character?.one_of_a_kind) return layout.placeSingleToken(characterId, column, row, character.kind === "pc")

    return layout.placeToken(characterId, column, row)
  },

  mark: markToken
}
