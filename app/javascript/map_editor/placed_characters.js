// The lines of « Mise en scène » (map_templates/_token_tool) whose character already stands on the map being drawn:
// « Sur la carte » under its name (Anthony's request of 5 December: which creatures of the list are already put).
// Read again each time the map is drawn, by the map editor and by the one of the game room: their tokens are those of
// the map they hold (layout.tokens). A creature of the bestiary is a new one at each token: never marked
export const showPlacedCharacters = (toolButtons, tokens) => {
  const placedIds = new Set(tokens.map((token) => String(token.character_id)))
  toolButtons.forEach((button) => {
    if (button.dataset.toolKind !== "token") return

    button.toggleAttribute("data-placed", placedIds.has(button.dataset.toolKey))
  })
}
