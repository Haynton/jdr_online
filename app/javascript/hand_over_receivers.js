// Who is within reach of a player's character (game_rooms/_hand_over_receivers): the tokens move between two openings
// of a window « Donner », so its list is asked again each time. A list loaded lazily the first time loads itself
export const reloadReceivers = (dialog) => {
  const frame = dialog.querySelector("turbo-frame[id^='hand-over-receivers']")
  if (frame?.complete) frame.reload()
}
