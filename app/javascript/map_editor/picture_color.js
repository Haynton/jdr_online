// The color around a map played on a picture (Anthony's request: the ground outside takes the main color of the
// picture): the average of its edges, read on a small copy of it, so that the picture seems to go on beyond the grid.
// Read on a copy loaded apart, asking the server for the right to read its pixels: a picture served elsewhere without
// that right (a canvas cannot read it) gives no color, and the ground of the map stays as it is
const sampleSize = 32
const edgeWidth = 3

// Calls back with "rgb(…)", or nothing when the pixels cannot be read
export function readEdgeColor(url, callBack) {
  const picture = new Image()
  picture.crossOrigin = "anonymous"
  picture.addEventListener("load", () => callBack(edgeColorOf(picture)))
  picture.addEventListener("error", () => callBack(null))
  picture.src = url
}

function edgeColorOf(picture) {
  try {
    const canvas = document.createElement("canvas")
    canvas.width = sampleSize
    canvas.height = sampleSize
    const context = canvas.getContext("2d", { willReadFrequently: true })
    context.drawImage(picture, 0, 0, sampleSize, sampleSize)
    return averageOfEdges(context.getImageData(0, 0, sampleSize, sampleSize).data)
  } catch {
    return null
  }
}

function averageOfEdges(pixels) {
  const totals = [0, 0, 0]
  let count = 0
  for (let row = 0; row < sampleSize; row++) {
    for (let column = 0; column < sampleSize; column++) {
      if (!isOnTheEdge(column, row)) continue

      const start = (row * sampleSize + column) * 4
      totals.forEach((_, channel) => { totals[channel] += pixels[start + channel] })
      count++
    }
  }
  const [red, green, blue] = totals.map((total) => Math.round(total / count))
  return `rgb(${red}, ${green}, ${blue})`
}

function isOnTheEdge(column, row) {
  const last = sampleSize - edgeWidth
  return column < edgeWidth || row < edgeWidth || column >= last || row >= last
}
