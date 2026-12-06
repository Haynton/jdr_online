// The twins, for the page, of the edges of app/models/map_edges (MapEdges): how each one is drawn, whether it stops
// the tokens. Changing one means changing the other
import wall from "map_edges/wall"
import stoneWall from "map_edges/stone_wall"
import lowWall from "map_edges/low_wall"
import door from "map_edges/door"

const mapEdges = { wall: wall, stone_wall: stoneWall, low_wall: lowWall, door: door }

// undefined for a key without a twin: the edge is not drawn
export const edgeOf = (key) => mapEdges[key]

// A wall put by hand stops the tokens, a low wall or a door does not (MapEdges#blocks_tokens?)
export const edgeBlocksTokens = (key) => Boolean(mapEdges[key]?.blocksTokens)

export const doorKey = door.key
