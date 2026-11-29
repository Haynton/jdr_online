// The controller of the zoom of the board of the game room (board_zoom_controller.js) that holds a map: its view (the
// point of the map under the pointer), its hand and its zoom, asked by the controllers of the room that sit beside it
export function boardZoomOf(application, map) {
  const board = map?.closest("[data-controller~='board-zoom']")
  return board ? application.getControllerForElementAndIdentifier(board, "board-zoom") : null
}
