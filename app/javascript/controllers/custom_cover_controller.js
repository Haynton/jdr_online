import { Controller } from "@hotwired/stimulus"

// The cover of their own a game master gives a table (game_tables/_custom_cover_choices).
// show: once framed in the window of avatar_cropper_controller.js (avatar-cropper:kept), the picture shows in its
// choice « Votre image », which is shown and chosen. The picture is read from the file field itself (a data: address):
// the blob: address of the cropper is revoked when it disconnects, and the picture broke (a « ? » in its frame).
// remove: « Retirer l'image » empties the field and the choice, and chooses the default cover (removal tells the
// server to take the saved picture away): a table never has a cover without a picture.
// The click on a radio button sends the usual events: the picture behind the name changes on the first step of the
// creation (cover_preview_controller.js), the form of the settings saves at once (auto_submit_controller.js)
export default class extends Controller {
  static targets = ["choice", "radio", "picture", "file", "removal"]
  static values = { defaultCover: String }

  async show() {
    const pictureUrl = await this.readFramedPicture()
    this.pictureTarget.src = pictureUrl
    this.radioTarget.dataset.coverUrl = pictureUrl
    this.removalTarget.value = ""
    this.choiceTarget.hidden = false
    this.choose(this.radioTarget)
  }

  remove() {
    this.fileTarget.value = ""
    this.removalTarget.value = "1"
    this.choiceTarget.hidden = true
    this.choose(this.defaultCoverRadio)
  }

  readFramedPicture() {
    const [file] = this.fileTarget.files
    return new Promise((resolve) => {
      const reader = new FileReader()
      reader.onload = () => resolve(reader.result)
      reader.readAsDataURL(file)
    })
  }

  get defaultCoverRadio() {
    const { form, name } = this.radioTarget
    return form.querySelector(`input[type="radio"][name="${name}"][value="${this.defaultCoverValue}"]`)
  }

  // A radio button already chosen sends no change when clicked: a second picture would not be saved
  choose(radio) {
    radio.checked = false
    radio.click()
  }
}
