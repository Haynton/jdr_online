import { Controller } from "@hotwired/stimulus"

// The frame of a picture to send (shared/_image_upload): a file dropped on it goes into its file field, which then
// says it changed, as if the file had been chosen. What listens to the field takes it from there: the framing window
// (avatar_cropper_controller.js), the form sent at once (file_drop_controller.js), the map of the room
// (room_map_editor_controller.js). While a file is dragged over it, the frame says so (data-dragging). A form sent
// later (the map of a table) shows the name of the file chosen, the picture being shown nowhere else (fileName)
export default class extends Controller {
  static targets = ["fileName"]

  // dragenter and dragover: without preventing them, the browser would open the file in the tab
  showDragging(event) {
    event.preventDefault()
    this.element.dataset.dragging = ""
  }

  hideDragging(event) {
    if (this.element.contains(event.relatedTarget)) return

    delete this.element.dataset.dragging
  }

  drop(event) {
    event.preventDefault()
    delete this.element.dataset.dragging
    const [file] = event.dataTransfer?.files ?? []
    if (!file) return

    this.putInField(file)
  }

  showFileName(event) {
    if (!this.hasFileNameTarget) return

    const [file] = event.target.files
    this.fileNameTarget.textContent = file?.name ?? ""
  }

  // One file only, as when it is chosen: the fields take one picture
  putInField(file) {
    const field = this.element.querySelector("input[type=file]")
    const transfer = new DataTransfer()
    transfer.items.add(file)
    field.files = transfer.files
    field.dispatchEvent(new Event("change", { bubbles: true }))
  }
}
