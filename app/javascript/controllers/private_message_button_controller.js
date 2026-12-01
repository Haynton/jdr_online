import { Controller } from "@hotwired/stimulus"

// A « Message privé » button (the quick sheet of a player): the chat opens on its field, which starts with « /mp » and
// the name (chat:whisper, heard by game_rooms/_chat)
export default class extends Controller {
  static values = { name: String }

  start() {
    window.dispatchEvent(new CustomEvent("chat:whisper", { detail: { name: this.nameValue } }))
  }
}
