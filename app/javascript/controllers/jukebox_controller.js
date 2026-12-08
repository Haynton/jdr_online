import { Controller } from "@hotwired/stimulus"
import { noteServerTime, playMusic, stopMusic, wakeMusic } from "jukebox_sound"

// The music of the table on this page (game_rooms/_jukebox), its state sent again by the server on each change
// (JukeboxSender, by morphing: stateValueChanged). While the browser keeps the page silent, it says so to
// « Activer la musique » (jukebox_prompt_controller.js) by jukebox:blocked, then jukebox:heard
export default class extends Controller {
  static values = { state: Object }

  stateValueChanged() {
    this.play()
  }

  disconnect() {
    stopMusic()
  }

  allow() {
    wakeMusic()
    this.play()
  }

  async play() {
    noteServerTime(this.stateValue.server_now)
    const heard = await playMusic(this.stateValue)
    this.dispatch(heard ? "heard" : "blocked", { target: window })
  }
}
