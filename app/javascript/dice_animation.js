// Whether the dice of a roll roll in the middle of the game room (shared/_dice_roll_card), « Animation des dés » in
// the display of the settings of the game (game_rooms/settings/_display): kept in this browser (localStorage, a
// convenience of each player), on unless turned off. Off, no die and no sound: the panel and the chat still say the
// result. The error pages keep their die, part of the page
export const DICE_ANIMATION_KEY = "game_room_dice_animation"
const TURNED_OFF = "off"

export function diceAnimationTurnedOn() {
  try {
    return localStorage.getItem(DICE_ANIMATION_KEY) !== TURNED_OFF
  } catch {
    return true
  }
}

export function turnDiceAnimation(on) {
  try {
    if (on) {
      localStorage.removeItem(DICE_ANIMATION_KEY)
    } else {
      localStorage.setItem(DICE_ANIMATION_KEY, TURNED_OFF)
    }
  } catch {
    // Storage blocked (private window): the dice stay as they are
  }
  window.dispatchEvent(new CustomEvent("dice-animation:change"))
}
