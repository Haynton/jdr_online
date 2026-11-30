// The tokens in play moved by the players while the game master edits the map in the game room (Anthony's decision of
// 30 November): the editor follows them, so that the game master sees a pawn move and never puts a token on a cell
// just taken. A token follows its move only where the game master left it: on a cell it has had in play since the
// editor opened (cellsInPlay); one he dragged keeps his place, his move wins at « Terminer ».
// boardTokens: the tokens in play of the page (game_rooms/_board_tokens: id, column, row...); editedTokens: the tokens
// of the drawing being edited (map_editor/play_tokens.js: board_token_id, column, row...)

// The cells each token has had in play, by its id: a Map of Sets of "column,row"
export function rememberCellsInPlay(cellsInPlay, boardTokens) {
  boardTokens.forEach(({ id, column, row }) => {
    if (!cellsInPlay.has(id)) cellsInPlay.set(id, new Set())
    cellsInPlay.get(id).add(cellKey(column, row))
  })
}

// The tokens of the drawing, those left where they were in play put on their cell in play now. Another token of the
// drawing on that cell makes room (the server keeps one token a cell): back to its own cell in play, or taken away
// when it was only put by the game master
export function followMoves(editedTokens, boardTokens, cellsInPlay) {
  const inPlay = new Map(boardTokens.map((token) => [token.id, token]))
  const followed = editedTokens.map((token) => {
    const now = inPlay.get(token.board_token_id)
    return now && wasInPlayThere(token, cellsInPlay) ? { ...token, column: now.column, row: now.row } : token
  })
  const movedCells = new Set(followed.filter((token, index) => token !== editedTokens[index])
                                     .map(({ column, row }) => cellKey(column, row)))
  return followed.flatMap((token, index) => {
    if (token !== editedTokens[index] || !movedCells.has(cellKey(token.column, token.row))) return [token]

    const own = inPlay.get(token.board_token_id)
    return own ? [{ ...token, column: own.column, row: own.row }] : []
  })
}

// The tokens in play as the editor compares them at « Terminer » (tokenChanges): their cells in play now, so that a
// move followed is not sent again as a move of the game master
export function withCellsInPlay(tokensAtOpening, boardTokens) {
  const inPlay = new Map(boardTokens.map((token) => [token.id, token]))
  return tokensAtOpening.map((token) => {
    const now = inPlay.get(token.id)
    return now ? { ...token, column: now.column, row: now.row } : token
  })
}

function wasInPlayThere({ board_token_id: id, column, row }, cellsInPlay) {
  return Boolean(cellsInPlay.get(id)?.has(cellKey(column, row)))
}

function cellKey(column, row) {
  return `${column},${row}`
}
