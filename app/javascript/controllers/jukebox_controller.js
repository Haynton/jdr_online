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
    try {
      const heard = await playMusic(this.stateValue)
      this.dispatch(heard ? "heard" : "blocked", { target: window })
    } catch {
      // The track could not be loaded (the network): asked again at the next change of the music
    }
  }

  // A state drawn late (a message of the table may come after a newer one) never puts back an older music
  skipOlderState(event) {
    const render = event.detail.render
    event.detail.render = async (stream) => {
      if (olderJukeboxState(stream)) return

      await render(stream)
    }
  }
}

const olderJukeboxState = (stream) => {
  const shown = document.getElementById(stream.target)
  const incoming = stream.templateElement.content.firstElementChild
  if (!shown?.dataset.jukeboxVersion || !incoming?.dataset.jukeboxVersion) return false

  return Number(incoming.dataset.jukeboxVersion) < Number(shown.dataset.jukeboxVersion)
}
