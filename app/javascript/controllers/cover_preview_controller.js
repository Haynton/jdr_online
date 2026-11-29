import { Controller } from "@hotwired/stimulus"

// The first step of the creation of a table, drawn as the table on its cover: a cover chosen changes the picture
// behind the name at once, and the caret waits at the end of the name (autofocus put it at the start of a name
// already typed, on a draft taken up again). Without JavaScript, the picture is the one saved, the choice still sent,
// and Enter goes to the next line of the name (taken away by the server)
export default class extends Controller {
  static targets = ["picture", "name"]

  connect() {
    if (!this.hasNameTarget || document.activeElement !== this.nameTarget) return

    const end = this.nameTarget.value.length
    this.nameTarget.setSelectionRange(end, end)
  }

  // The name is typed in a text area of one line that wraps: Enter sends the form, as in a field, instead of a line break
  submit(event) {
    event.preventDefault()
    this.nameTarget.form.requestSubmit()
  }

  show(event) {
    this.pictureTarget.src = event.currentTarget.dataset.coverUrl
  }
}
