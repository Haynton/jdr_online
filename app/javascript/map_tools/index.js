// The tools that change a map: what each does where it is applied (apply) and shows under the pointer (mark). The
// editor asks the tool in hand instead of deciding « by the tool »; a tool that is not one of them changes nothing
import floor from "map_tools/floor"
import edge from "map_tools/edge"
import object from "map_tools/object"
import eraser from "map_tools/eraser"
import remover from "map_tools/remover"
import blocker from "map_tools/blocker"
import sideBlocker from "map_tools/side_blocker"
import token from "map_tools/token"
import creature from "map_tools/creature"
import event from "map_tools/event"

const mapTools = [floor, edge, object, eraser, remover, blocker, sideBlocker, token, creature, event]
const noMapTool = { kind: "none", apply: () => false, mark: () => {} }

export const mapToolOf = (kind) => mapTools.find((mapTool) => mapTool.kind === kind) ?? noMapTool

export const worksOnPicture = (kind) => Boolean(mapToolOf(kind).worksOnPicture)
