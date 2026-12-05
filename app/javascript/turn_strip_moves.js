// When the turn passes, the strip turns around the card (TurnCardsHelper, the carousel of the mock-up
// turn-actions.html) and every picture slides one place. The card itself changes at once, without a move (« enlève
// l'animation sur la grosse carte », Anthony, 5 December, after several tries). The one going round, from one end of
// the strip to the other, and the one who has played, coming out of the card, show at their new place instead of
// crossing the strip (moved inside its list past its end, a picture made the list scroll: « ça décale les thumbnails
// de gauche »). Noted before the server sends the strip again (noteTheTurnStrip), played once the new strip is in
// the page and its sides have put away behind « +N » what does not fit (moveTheTurnStrip). The tab of the game master
// gets the same strip twice (the answer to his click, then his stream): the second one plays the same moves again
// from where they were, instead of starting them over
const DURATION = 450
const EASING = "cubic-bezier(0.2, 0.8, 0.2, 1)"
const MIDDLE_CARD = "section[data-group-key]"

// The strip before it was sent again: the fighter of the card, its box, the box of each picture in sight
let noted = null
// The moves of the turn playing now, and when they started
let playing = null

export const noteTheTurnStrip = (strip, portraits) => {
  const card = strip.querySelector(MIDDLE_CARD)
  if (!card) return (noted = null)

  noted = {
    key: card.dataset.groupKey,
    cardBox: card.getBoundingClientRect(),
    pictures: new Map(shownPortraits(portraits).map((portrait) => [portrait.dataset.groupKey,
                                                                   portrait.getBoundingClientRect()]))
  }
}

// True when the turn has passed and the places moved here: the strip then leaves them alone
export const moveTheTurnStrip = (strip, portraits) => {
  const before = noted
  noted = null
  const card = strip.querySelector(MIDDLE_CARD)
  if (!before || !card || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return false

  const elapsed = playing ? performance.now() - playing.at : DURATION
  if (playing?.key === card.dataset.groupKey && elapsed < DURATION) return play(strip, elapsed)
  if (card.dataset.groupKey === before.key) return false

  playing = { key: card.dataset.groupKey, at: performance.now(), places: placeMoves(card, portraits, before) }
  return play(strip, 0)
}

const play = (strip, elapsed) => {
  playing.places.forEach(({ key, frames }) => {
    const place = strip.querySelector(`[data-combat-strip-target=portrait][data-group-key="${key}"]`)?.closest("li")
    if (place) place.animate(frames, { duration: DURATION, easing: EASING }).currentTime = elapsed
  })
  return true
}

// What each place in sight does: slides from where its picture stood, or shows at its place when it was not on the
// same side of the card (going round, out of the card, out of « +N »)
const placeMoves = (card, portraits, before) => {
  const cardBox = card.getBoundingClientRect()
  return shownPortraits(portraits).flatMap((portrait) => {
    const key = portrait.dataset.groupKey
    const box = portrait.getBoundingClientRect()
    const was = before.pictures.get(key)
    if (!was || sideOf(was, before.cardBox) !== sideOf(box, cardBox)) {
      return [{ key, frames: showingAtItsPlace(portrait.closest("li")) }]
    }
    if (was.left === box.left) return []

    return [{ key, frames: [{ transform: `translateX(${was.left - box.left}px)` }, { transform: "none" }] }]
  })
}

// Up to its own opacity: faded at once for the one who has played (« le passage des vignettes en grisé est un peu
// lent », Anthony, 5 December: it came up whole, then dropped to faded at the end)
export const showingAtItsPlace = (place) => {
  return [{ opacity: 0, transform: "scale(0.6)" }, { opacity: getComputedStyle(place).opacity, transform: "none" }]
}

const sideOf = (box, cardBox) => {
  return box.left + box.width / 2 < cardBox.left + cardBox.width / 2 ? "left" : "right"
}

// The pictures in sight: not those put away behind « +N »
const shownPortraits = (portraits) => {
  return portraits.filter((portrait) => portrait.getClientRects().length > 0)
}
