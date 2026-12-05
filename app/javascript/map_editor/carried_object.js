// An object put, taken back in hand by one click with no tool in hand (Anthony's request of 5 December: before, it was
// dragged with the button held, without the outline of an object about to be put). It leaves the map and becomes the
// tool of its kind, its direction kept, outlined under the pointer like any object to put (map_tools/object.js,
// carried: true). The next click puts it, and the tool is put down; put down otherwise (Escape, a right click, another
// tool, undo, the end of the editing), it goes back where it was. Taken and put again: one step of the history.
// Read by the map editor and by the one of the game room
export default class CarriedObject {
  static takeAt(layout, column, row) {
    const placedObject = !layout.isPicture() && layout.objectAt(column, row)
    if (!placedObject) return null

    const before = layout.snapshot()
    layout.removeObjectAt(column, row)
    return new CarriedObject(placedObject, before)
  }

  constructor(placedObject, before) {
    this.placedObject = placedObject
    this.before = before
  }

  get tool() {
    return { kind: "object", key: this.placedObject.key, carried: true }
  }

  get rotation() {
    return this.placedObject.rotation ?? 0
  }

  putBack(layout) {
    layout.objects.push(this.placedObject)
  }
}
