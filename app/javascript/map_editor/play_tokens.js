// The tokens in play on the board (board_tokens), in the map editor of the game room (Anthony's request: the
// characters, the enemies and the traps are placed from the editor too). The editor works on them as on the tokens of a
// drawing (MapLayout, the tools « token » and « creature »), each keeping the id of its token in play; at « Terminer »,
// what changed is sent: the tokens taken away (their ids), the tokens put (BoardTokensEditor on the server).
// boardTokens: the tokens of the page of the game master (game_rooms/_board_tokens: id, character_id, column, row,
// hidden, kind, picture, character_name)

// As tokens of a drawing
export function tokensForEditing(boardTokens) {
  return boardTokens.map(({ id, character_id: characterId, column, row, hidden }) => {
    return { character_id: characterId, column, row, hidden, board_token_id: id }
  })
}

// Who they are, for their drawing (name, kind, picture), by the id of their character
export function charactersOfTokens(boardTokens) {
  return Object.fromEntries(boardTokens.map((token) => {
    return [token.character_id, { name: token.character_name ?? token.name, kind: token.kind, picture: token.picture }]
  }))
}

// What the editor changed: the tokens in play no longer there, the tokens put (without a token in play)
export function tokenChanges(boardTokens, editedTokens) {
  const kept = new Set(editedTokens.map((token) => token.board_token_id).filter(Boolean))
  return {
    removed: boardTokens.map((token) => token.id).filter((id) => !kept.has(id)),
    added: editedTokens.filter((token) => !token.board_token_id)
                       .map(({ character_id: characterId, column, row }) => ({ character_id: characterId, column, row }))
  }
}

// The drawing without its tokens: the board draws the tokens in play itself
export function withoutTokens(drawing) {
  const { tokens, ...rest } = drawing
  return rest
}
