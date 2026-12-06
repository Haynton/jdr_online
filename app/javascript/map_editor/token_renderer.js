// The tokens of the non-player characters and enemies of a table on its map, drawn over everything in the editor: a
// round counter in the color of its role (an enemy in red, a non-player character in green), the first letters of its
// name, and its number when the same character has several tokens on the map (a band: « Gobelin 2 »)
import { cellSize } from "map_editor/square_grid"
import { createSvgElement } from "map_editor/svg"
import { enemyToken, npcToken, playerToken, ink, tokenLetters, allowedMark, refusedMark } from "map_editor/palette"

const tokenRadius = cellSize * 0.4
const hiddenTokenOpacity = 0.5
const downVeilOpacity = 0.6
const walkStepDuration = 90
const skullJaw = "m12.5 17-.5-1-.5 1h1z"
const skullHead = "M15 22a1 1 0 0 0 1-1v-1a2 2 0 0 0 1.56-3.25 8 8 0 1 0-11.12 0A2 2 0 0 0 8 20v1a1 1 0 0 0 1 1z"
let picturesDrawn = 0

// characters: { id: { name, kind } }, from the page
export const renderTokens = (group, tokens, characters) => {
  if (tokens.length === 0) return

  const layer = createSvgElement("g", { "pointer-events": "none" }, group)
  const countByCharacter = new Map()
  tokens.forEach((token) => countByCharacter.set(token.character_id, (countByCharacter.get(token.character_id) ?? 0) + 1))
  const numbers = new Map()
  tokens.forEach((token) => {
    const character = characters[token.character_id]
    if (!character) return

    numbers.set(token.character_id, (numbers.get(token.character_id) ?? 0) + 1)
    const number = countByCharacter.get(token.character_id) > 1 ? numbers.get(token.character_id) : null
    const centerX = (token.column + 0.5) * cellSize
    const centerY = (token.row + 0.5) * cellSize
    const startsHidden = token.hidden !== false
    drawToken(createSvgElement("g", { opacity: startsHidden ? hiddenTokenOpacity : 1 }, layer), centerX, centerY,
              character, number)
    if (startsHidden) drawHiddenMark(layer, centerX - tokenRadius * 0.75, centerY + tokenRadius * 0.75)
  })
}

// Each token redrawn only when what it shows changed, by its id: the others stay the same element, so a click, a hover
// or the menu of a token survive a list that arrives (a player who moves). The marks of aim and the ghost of a drag,
// without an id, are left as they are
export const renderBoardTokens = (layer, tokens) => {
  const drawnById = new Map([...layer.querySelectorAll(":scope > [data-board-token-id]")]
    .map((group) => [group.dataset.boardTokenId, group]))
  tokens.forEach((token) => {
    const id = String(token.id)
    const drawn = drawnById.get(id)
    drawnById.delete(id)
    if (drawn?.dataset.drawnAs === drawnAs(token)) return showWhereItsDataSays(drawn)

    const group = drawBoardToken(token)
    drawn ? drawn.replaceWith(group) : layer.appendChild(group)
    if (drawn) walkTheWay(group, token, drawn)
  })
  drawnById.forEach((group) => group.remove())
}

// A token someone else moved walks its way cell by cell instead of jumping (the walk the server counted). Never the
// token this page slid itself (data-settling), nor one drawn elsewhere than where the walk starts
const walkTheWay = (group, token, drawn) => {
  const way = token.walk
  if (!way || drawn.hasAttribute("data-settling") || !drawnOn(drawn, way[0])) return
  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

  const keyframes = way.map(([column, row]) => {
    return { transform: `translate(${(column - token.column) * cellSize}px, ${(row - token.row) * cellSize}px)` }
  })
  group.animate(keyframes, { duration: walkStepDuration * (way.length - 1) })
}

const drawnOn = (drawn, [column, row]) => {
  const [drawnColumn, drawnRow] = JSON.parse(drawn.dataset.drawnAs)
  return drawnColumn === column && drawnRow === row
}

// The slide or the drag of its group ends: a drag still under way is shown again by its controller just after
const showWhereItsDataSays = (group) => {
  group.removeAttribute("style")
  group.removeAttribute("data-settling")
}

const drawnAs = (token) => JSON.stringify([token.column, token.row, token.hidden, token.name, token.kind, token.picture,
                                           token.down, token.number, token.letter, token.character_name,
                                           token.video_identity])

const drawBoardToken = (token) => {
  const tokenGroup = createSvgElement("g", { "data-board-token-id": token.id, "data-hidden": token.hidden,
                                             "data-name": token.name, "data-kind": token.kind,
                                             "data-character-name": token.character_name ?? "",
                                             "data-video-identity": token.video_identity ?? "",
                                             "data-drawn-as": drawnAs(token) })
  const centerX = (token.column + 0.5) * cellSize
  const centerY = (token.row + 0.5) * cellSize
  const drawing = createSvgElement("g", { opacity: token.hidden ? hiddenTokenOpacity : 1 }, tokenGroup)
  drawToken(drawing, centerX, centerY, token, token.number)
  if (token.hidden) drawHiddenMark(tokenGroup, centerX - tokenRadius * 0.75, centerY + tokenRadius * 0.75)
  if (token.letter) drawLetter(tokenGroup, centerX - tokenRadius * 0.75, centerY - tokenRadius * 0.75, token.letter)
  return tokenGroup
}

const drawLetter = (group, centerX, centerY, letter) => {
  createSvgElement("circle", { cx: centerX, cy: centerY, r: 4.2, fill: allowedMark, stroke: tokenLetters,
                               "stroke-width": 0.8 }, group)
  const label = createSvgElement("text", { x: centerX, y: centerY, "text-anchor": "middle", "dominant-baseline": "central",
                                           fill: tokenLetters, "font-size": letter.length > 1 ? 4 : 5.5,
                                           "font-weight": 700, "font-family": "Inter, sans-serif" }, group)
  label.textContent = letter
}

export const drawHiddenMark = (group, centerX, centerY) => {
  createSvgElement("circle", { cx: centerX, cy: centerY, r: 4.2, fill: ink, stroke: tokenLetters, "stroke-width": 0.8 },
                   group)
  createSvgElement("ellipse", { cx: centerX, cy: centerY, rx: 2.4, ry: 1.4, fill: "none", stroke: tokenLetters,
                                "stroke-width": 0.7 }, group)
  createSvgElement("line", { x1: centerX - 2.4, y1: centerY + 2.2, x2: centerX + 2.4, y2: centerY - 2.2,
                             stroke: tokenLetters, "stroke-width": 0.8, "stroke-linecap": "round" }, group)
}

// down: a fighter at 0 hit points (BoardTokensHelper), dying or defeated
export const drawToken = (group, centerX, centerY, { name, kind, picture, down = false }, number = null) => {
  createSvgElement("circle", { cx: centerX, cy: centerY + 1, r: tokenRadius, fill: ink, opacity: 0.25 }, group)
  createSvgElement("circle", { cx: centerX, cy: centerY, r: tokenRadius, fill: tokenColorOf(kind) }, group)
  if (picture) {
    picturesDrawn += 1
    drawPicture(group, centerX, centerY, picture, `token-picture-${picturesDrawn}`)
  } else {
    const letters = createSvgElement("text", { x: centerX, y: centerY, "text-anchor": "middle",
                                               "dominant-baseline": "central", fill: tokenLetters, "font-size": 8,
                                               "font-weight": 700, "font-family": "Inter, sans-serif" }, group)
    letters.textContent = initialsOf(name)
  }
  createSvgElement("circle", { cx: centerX, cy: centerY, r: tokenRadius, fill: "none", stroke: tokenLetters,
                               "stroke-width": 1.4 }, group)
  if (down) drawDownMark(group, centerX, centerY)
  if (number) drawNumber(group, centerX + tokenRadius * 0.75, centerY - tokenRadius * 0.75, number)
}

// At 0 hit points (« à terre », Anthony's request of 5 December): the token darkened, a red ring, a skull (Lucide
// skull, see app/views/shared/icons/LUCIDE-LICENSE.txt) in white over it, seen from far on the board
const drawDownMark = (group, centerX, centerY) => {
  createSvgElement("circle", { cx: centerX, cy: centerY, r: tokenRadius, fill: ink, opacity: downVeilOpacity }, group)
  createSvgElement("circle", { cx: centerX, cy: centerY, r: tokenRadius, fill: "none", stroke: refusedMark,
                               "stroke-width": 1.6 }, group)
  const skull = createSvgElement("g", { transform: `translate(${centerX - 6} ${centerY - 6.2}) scale(0.5)`, fill: "none",
                                        stroke: tokenLetters, "stroke-width": 2, "stroke-linecap": "round",
                                        "stroke-linejoin": "round" }, group)
  createSvgElement("path", { d: skullJaw }, skull)
  createSvgElement("path", { d: skullHead }, skull)
  createSvgElement("circle", { cx: 15, cy: 12, r: 1 }, skull)
  createSvgElement("circle", { cx: 9, cy: 12, r: 1 }, skull)
}

const tokenColorOf = (kind) => {
  if (kind === "monster") return enemyToken
  return kind === "pc" ? playerToken : npcToken
}

const drawPicture = (group, centerX, centerY, url, clipId) => {
  const clip = createSvgElement("clipPath", { id: clipId }, group)
  createSvgElement("circle", { cx: centerX, cy: centerY, r: tokenRadius }, clip)
  createSvgElement("image", { href: url, x: centerX - tokenRadius, y: centerY - tokenRadius, width: tokenRadius * 2,
                              height: tokenRadius * 2, preserveAspectRatio: "xMidYMid slice",
                              "clip-path": `url(#${clipId})` }, group)
}

const drawNumber = (group, centerX, centerY, number) => {
  createSvgElement("circle", { cx: centerX, cy: centerY, r: 4.2, fill: tokenLetters, stroke: ink, "stroke-width": 0.8 },
                   group)
  const label = createSvgElement("text", { x: centerX, y: centerY, "text-anchor": "middle", "dominant-baseline": "central",
                                           fill: ink, "font-size": 5.5, "font-weight": 700,
                                           "font-family": "Inter, sans-serif" }, group)
  label.textContent = number
}

// « Guerrier gobelin » gives « GG », « Aubergiste » « AU »
const initialsOf = (name) => {
  const words = name.trim().split(/\s+/).filter(Boolean)
  if (words.length > 1) return (words[0][0] + words[1][0]).toUpperCase()

  return (words[0] ?? "?").slice(0, 2).toUpperCase()
}
