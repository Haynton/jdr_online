// The tools of the map editor that change the map, each in its module, the same way the floors, the edges and the
// objects are (map_floors, map_edges, map_objects): what it does to the map where it is applied (apply), and what it
// shows under the pointer before (mark, with map_editor/pointer_marks.js). The editor asks the tool in hand
// (mapToolOf) instead of deciding « by the tool », so that another page (the game room) can use the same tools.
// What they read and change is given to them (a context: the layout, the grid, the tool in hand with its key, the
// stroke under way, the size of the brush, the direction of the next object, the characters of the tokens, how a
// creature is copied). worksOnPicture: the tool acts on a map played on a picture, where dragging moves the map
// otherwise. A tool that is not one of them (the hand, no tool) changes nothing and shows nothing
import floor from "map_tools/floor"
import edge from "map_tools/edge"
import object from "map_tools/object"
import eraser from "map_tools/eraser"
import remover from "map_tools/remover"
import blocker from "map_tools/blocker"
import token from "map_tools/token"
import creature from "map_tools/creature"
import event from "map_tools/event"

const mapTools = [floor, edge, object, eraser, remover, blocker, token, creature, event]
const noMapTool = { kind: "none", apply: () => false, mark: () => {} }

export function mapToolOf(kind) {
  return mapTools.find((mapTool) => mapTool.kind === kind) ?? noMapTool
}

export function worksOnPicture(kind) {
  return Boolean(mapToolOf(kind).worksOnPicture)
}
