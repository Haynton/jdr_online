import { Controller } from "@hotwired/stimulus"
import SquareGrid from "map_editor/square_grid"
import { renderMap } from "map_editor/map_renderer"
import { renderPicture } from "map_editor/picture_renderer"
import { addMapPatterns } from "map_editor/patterns"
import { createSvgElement } from "map_editor/svg"
import { voidGround } from "map_editor/palette"
import { renderBlockedCells, renderBlockedSides, renderNaturalBlocks } from "map_editor/blocked_renderer"
import { naturalBlocks } from "map_editor/passage"
import { renderTokens } from "map_editor/token_renderer"
import { renderEvents } from "map_editor/event_renderer"

// The preview of a map on its card of « Mes cartes » (Anthony's request): its drawing, drawn like in the editor, or
// its picture under its grid. A map of a table shows its blocked zones, its events and its tokens over it (tokenCharacters: who
// they are). The textures of the floors are added once to the page, shared by every preview
export default class extends Controller {
  static values = { layout: Object, columns: Number, rows: Number, pictureUrl: String, tokenCharacters: Object,
                    showNaturalBlocks: Boolean, groundDots: { type: Boolean, default: true } }

  connect() {
    addSharedPatternsOnce()
    this.element.style.backgroundColor = voidGround
    this.grid = new SquareGrid(this.columnsValue, this.rowsValue)
    this.drawing = createSvgElement("g", {})
    this.element.prepend(this.drawing)
    this.draw()
    this.drawAfterMorph = () => this.drawAgainIfEmptied()
    document.addEventListener("turbo:morph", this.drawAfterMorph)
  }

  disconnect() {
    document.removeEventListener("turbo:morph", this.drawAfterMorph)
  }

  // A refresh by morphing (a window saved, a map imported or deleted) puts the <svg> back as the server writes it,
  // empty, without connecting the controller again: the thumbnails stayed blank (Anthony's report)
  drawAgainIfEmptied() {
    if (this.element.contains(this.drawing)) return

    this.element.prepend(this.drawing)
    this.drawAgain()
  }

  // A new drawing (the board of the game room, changed by the game master during the game: room_map_tools_controller.js)
  // is drawn again in place: the view, the tokens over it stay
  layoutValueChanged() {
    this.drawAgain()
  }

  // A grid of another size or a new picture, in the map editor of the game room: drawn again in place too
  columnsValueChanged() {
    this.drawAgain()
  }

  rowsValueChanged() {
    this.drawAgain()
  }

  pictureUrlValueChanged() {
    this.drawAgain()
  }

  // The dots of the empty ground: shown by the map editor of the game room while it is open, hidden on the board
  groundDotsValueChanged() {
    this.drawAgain()
  }

  drawAgain() {
    if (!this.drawing) return

    this.grid = new SquareGrid(this.columnsValue, this.rowsValue)
    this.drawing.replaceChildren()
    this.draw()
  }

  draw() {
    if (this.layoutValue.mode === "picture") return this.drawPicture()

    const floors = new Map(Object.entries(this.layoutValue.floors))
    const edges = new Map(Object.entries(this.layoutValue.edges))
    renderMap(this.drawing, { grid: this.grid, floors, edges, objects: this.layoutValue.objects || [],
                              showGroundDots: this.groundDotsValue })
    if (this.showNaturalBlocksValue) {
      renderNaturalBlocks(this.drawing, this.grid, naturalBlocks({ grid: this.grid, floors, edges }))
    }
    this.drawWhatIsPut()
  }

  drawWhatIsPut() {
    renderBlockedCells(this.drawing, new Set(this.layoutValue.blocked || []))
    renderBlockedSides(this.drawing, new Set(this.layoutValue.blocked_sides || []))
    renderEvents(this.drawing, this.layoutValue.events || [])
    renderTokens(createSvgElement("g", {}, this.drawing), this.layoutValue.tokens || [], this.tokenCharactersValue)
  }

  // Its proportions known once it is loaded
  drawPicture() {
    const picture = new Image()
    picture.addEventListener("load", () => {
      renderPicture(this.drawing, { grid: this.grid, url: this.pictureUrlValue, picture: this.layoutValue.picture,
                                    ratio: picture.naturalHeight / picture.naturalWidth })
      this.drawWhatIsPut()
    })
    picture.src = this.pictureUrlValue
  }
}

const addSharedPatternsOnce = () => {
  if (document.getElementById("map-pattern-wood")) return

  const patternsHolder = createSvgElement("svg", { id: "map-patterns", width: 0, height: 0, "aria-hidden": "true",
                                                   style: "position: absolute", "data-turbo-permanent": "" },
                                          document.body)
  addMapPatterns(patternsHolder)
}
