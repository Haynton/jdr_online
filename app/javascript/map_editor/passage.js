// What stops a token by itself on a drawn map, the twin of MapPassage (app/models/map_passage.rb), shown in the editor
// while the game master paints the blocked zones (Anthony's request: to see what blocks already). Changing one means
// changing the other. The empty ground, the walls a room or stones draw by themselves (read from the twins of the
// floors, like map_renderer.js draws them): towards open air, a floor walls itself unless it is open air or water;
// two other floors side by side are never walled (no wall is drawn between them). A door put in such a
// wall is a way through. The walls put by hand stop the tokens too (edgeBlocksTokens), the low walls and the doors do
// not. A map played on a picture blocks nothing by itself
import { floorOf, isAir } from "map_floors"
import { doorKey, edgeBlocksTokens } from "map_edges"
import { cellKey, cellPosition, sideKey } from "map_editor/square_grid"

const stoneWallKey = "stone_wall"

// The ink wall of a room, the stone wall of a paving (MapFloors::Base#walls_block?)
const hasStoneWalls = (floor) => floor.wallKey === stoneWallKey
const wallsBlock = (floor) => Boolean(floor.inkBorder) || hasStoneWalls(floor)

const isWalled = (floor, neighbour) => {
  if (neighbour.open && !isAir(floor)) return wallsBlock(floor)
  if (floor.open && !isAir(neighbour)) return wallsBlock(neighbour)

  return false
}

const sideBlocked = (side, floor, neighbour, edges) => {
  if (edgeBlocksTokens(edges.get(side))) return true

  return edges.get(side) !== doorKey && isWalled(floor, neighbour)
}

const blockedSides = (grid, floors, edges) => {
  const sides = []
  const seen = new Set()
  floors.forEach((floorKey, key) => {
    const floor = floorOf(floorKey)
    const [column, row] = cellPosition(key)
    if (!floor || !grid.inside(column, row)) return

    grid.neighbours(column, row).forEach(([neighbourColumn, neighbourRow], sideIndex) => {
      const neighbour = floorOf(floors.get(cellKey(neighbourColumn, neighbourRow)))
      const side = sideKey([column, row], [neighbourColumn, neighbourRow])
      if (!neighbour || !grid.inside(neighbourColumn, neighbourRow) || seen.has(side)) return
      if (!sideBlocked(side, floor, neighbour, edges)) return

      seen.add(side)
      sides.push({ column, row, sideIndex })
    })
  })
  return sides
}

// { emptyCells: [[column, row], ...], sides: [{ column, row, sideIndex }, ...] }, each side seen once
export const naturalBlocks = ({ grid, floors, edges }) => {
  const emptyCells = []
  for (let column = 0; column < grid.columns; column++) {
    for (let row = 0; row < grid.rows; row++) {
      if (!floorOf(floors.get(cellKey(column, row)))) emptyCells.push([column, row])
    }
  }
  return { emptyCells, sides: blockedSides(grid, floors, edges) }
}
