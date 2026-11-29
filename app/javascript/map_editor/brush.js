// The brush of the map editor (Anthony's requests: the floors, the blocked zones, the eraser and Take object away paint
// a square of cells at a time; the walls stay one side at a time), shared by the tools that use it (map_tools)

// The square of the brush around the cell aimed at (a little more to the right and below for an even side), cut by
// the edges of the grid: [[column, row], ...]
export function brushCells(grid, { column, row }, size) {
  const firstOffset = -Math.floor((size - 1) / 2)
  const offsets = Array.from({ length: size }, (_, index) => firstOffset + index)
  return offsets.flatMap((rowOffset) => offsets.map((columnOffset) => [column + columnOffset, row + rowOffset]))
    .filter(([brushColumn, brushRow]) => grid.inside(brushColumn, brushRow))
}

// Changes each cell; true when one of them changed
export function changeEachCell(cells, changeCell) {
  return cells.map(([column, row]) => changeCell(column, row)).some(Boolean)
}
