// Moving around a map shown in an <svg>, the same in the map editor and on the board of the game room (Anthony's
// request: the game room uses the tools of the editor): the zoom (its buttons, the wheel, the pinch of a touchpad or
// of two fingers, the gestures of Safari), moving the map (a drag, two fingers sliding on a touchpad), the point of the
// map under the pointer. The part of the map shown is a BoardView (map_editor/board_view.js); each change shows it at
// once in the <svg> (its viewBox). Who starts a drag (the hand, the space bar, the middle button) is the page's choice
import { isTouchpadSlide, wheelPixels, pinchShape } from "map_editor/gestures"

const zoomStep = 1.25

export default class BoardNavigation {
  constructor(svg, view) {
    this.svg = svg
    this.view = view
  }

  // The board has a new size (first display, window resized) or its floating pieces moved
  resize(width, height, insets) {
    this.view.resize(width, height, insets)
    this.show()
  }

  show() {
    this.svg.setAttribute("viewBox", this.view.viewBox())
  }

  zoomIn() {
    this.view.zoomAround([this.view.centerX, this.view.centerY], zoomStep)
    this.show()
  }

  zoomOut() {
    this.view.zoomAround([this.view.centerX, this.view.centerY], 1 / zoomStep)
    this.show()
  }

  zoomInForCellsOf(pixels) {
    this.view.zoomInForCellsOf(pixels)
    this.show()
  }

  showWholeMap() {
    this.view.fitWholeMap()
    this.show()
  }

  // Two fingers sliding on a touchpad move the map (Anthony's request, like Figma: holding space was a chore); a pinch
  // of a touchpad (a wheel with ctrlKey, in small steps) and the wheel of a mouse zoom
  wheel(event) {
    event.preventDefault()
    if (!event.ctrlKey && isTouchpadSlide(event)) {
      this.view.moveByPixels(-event.deltaX, -event.deltaY)
    } else {
      const speed = event.ctrlKey ? 0.01 : 0.0015
      this.view.zoomAround(this.pointAt(event), Math.exp(-wheelPixels(event) * speed))
    }
    this.show()
  }

  // Safari sends the pinch of a touchpad as gestures, not as a wheel: without them, it zoomed the whole page instead
  // of the map. scale is counted from the start of the gesture
  startGesture(event) {
    event.preventDefault()
    this.gestureScale = 1
  }

  gesture(event) {
    event.preventDefault()
    this.view.zoomAround(this.pointAt(event), event.scale / this.gestureScale)
    this.gestureScale = event.scale
    this.show()
  }

  // A drag that moves the map, from where the pointer was pressed
  startMoving(event) {
    this.movingFrom = [event.clientX, event.clientY]
  }

  isMoving() {
    return Boolean(this.movingFrom)
  }

  move(event) {
    this.view.moveByPixels(event.clientX - this.movingFrom[0], event.clientY - this.movingFrom[1])
    this.movingFrom = [event.clientX, event.clientY]
    this.show()
  }

  stopMoving() {
    this.movingFrom = null
  }

  // Two fingers on the board: they zoom by their spread and move the map by their middle. activePointers: the pointers
  // pressed, { pointerId => [x, y] }
  startPinch(activePointers) {
    this.movingFrom = null
    this.pinchShape = pinchShape(activePointers)
  }

  isPinching() {
    return Boolean(this.pinchShape)
  }

  pinch(activePointers) {
    const shape = pinchShape(activePointers)
    this.view.zoomAround(this.pointAt({ clientX: shape.middle[0], clientY: shape.middle[1] }),
                         shape.distance / this.pinchShape.distance)
    this.view.moveByPixels(shape.middle[0] - this.pinchShape.middle[0], shape.middle[1] - this.pinchShape.middle[1])
    this.pinchShape = shape
    this.show()
  }

  stopPinch() {
    this.pinchShape = null
  }

  // The point of the map under the pointer. From the view itself rather than getScreenCTM, which some browsers count
  // wrong on a board resized or rounded: the zoom then went around the wrong point, and the map drifted off the middle
  pointAt(event) {
    const box = this.svg.getBoundingClientRect()
    return this.view.pointAt(event.clientX - box.left, event.clientY - box.top)
  }
}
