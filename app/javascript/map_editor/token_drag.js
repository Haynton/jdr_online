// A token dragged on a board, the same in the game room (room_board_controller.js) and on the home page
// (home_board_controller.js): it follows the pointer, a faded copy stays on its start, it slides to its cell
import { cellSize } from "map_editor/square_grid"

const ghostOpacity = 0.4
const fadeDuration = 150

export const cellUnderCentre = ([left, top]) => {
  return [Math.floor((left + cellSize / 2) / cellSize), Math.floor((top + cellSize / 2) / cellSize)]
}

// The token follows the pointer, its centre kept inside the cell it can reach: a wall or the edge of the map holds it back
export const heldCorner = ({ corner: [left, top], cell: [column, row] }) => {
  const half = cellSize / 2
  return [clamp(left, column * cellSize - half, column * cellSize + half),
          clamp(top, row * cellSize - half, row * cellSize + half)]
}

// A style rather than the transform attribute: only a style slides with a transition
export const placeTokenAt = (tokenGroup, token, [left, top]) => {
  tokenGroup.style.transform = `translate(${left - token.column * cellSize}px, ${top - token.row * cellSize}px)`
}

export const motionReduced = () => {
  return window.matchMedia("(prefers-reduced-motion: reduce)").matches
}

// From transparent to seen, at once when the device asks for less motion
export const fadeIn = (element) => {
  if (motionReduced()) return

  element.style.opacity = "0"
  element.style.transition = `opacity ${fadeDuration}ms ease-out`
  element.getBoundingClientRect()
  element.style.opacity = "1"
}

// It takes no pointer and no id, so nothing picks it; taken away with the drag
export const leaveGhostAtStart = (map, tokenGroup) => {
  if (map.querySelector("[data-drag-ghost]")) return

  const ghost = tokenGroup.cloneNode(true)
  ghost.removeAttribute("data-board-token-id")
  ghost.style.removeProperty("transform")
  ghost.setAttribute("data-drag-ghost", "")
  ghost.setAttribute("opacity", ghostOpacity)
  ghost.setAttribute("pointer-events", "none")
  giveOwnClipIds(ghost)
  tokenGroup.before(ghost)
}

const clamp = (value, lowest, highest) => {
  return Math.min(Math.max(value, lowest), highest)
}

// A copy of a token keeps the clip of its picture: its own id, an id being unique in the page
const giveOwnClipIds = (copy) => {
  copy.querySelectorAll("clipPath").forEach((clip) => {
    const ownId = `${clip.id}-ghost`
    copy.querySelectorAll(`[clip-path="url(#${clip.id})"]`).forEach((clipped) => {
      clipped.setAttribute("clip-path", `url(#${ownId})`)
    })
    clip.id = ownId
  })
}
