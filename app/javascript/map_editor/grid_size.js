// The size of the grid of a map, chosen by its number of columns (« Grille »), the same in the map editor and in the
// map editor of the game room: the rows follow the proportions of the grid as it was opened (ratio: rows / columns),
// or, on a map played on a picture whose proportions are known, the proportions of the picture (rows rounded down:
// no empty cell); both within the bounds of a grid, the same as MapTemplate::GRID_SIZES
import { rowsOverPicture } from "map_editor/picture_settings"

const smallestGridSize = 10
const largestGridSize = 60

export function gridSizeFor(typedColumns, { currentColumns, ratio, followsPicture }) {
  const rowsFor = (columns) => (followsPicture ? rowsOverPicture(columns, ratio) : Math.round(columns * ratio))
  const fewestColumns = Math.max(smallestGridSize, Math.ceil(smallestGridSize / ratio))
  const mostColumns = Math.min(largestGridSize, Math.floor(largestGridSize / ratio))
  const columns = Math.min(mostColumns, Math.max(fewestColumns, typedColumns || currentColumns))
  return { columns, rows: rowsFor(columns) }
}
