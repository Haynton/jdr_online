import { Controller } from "@hotwired/stimulus"
import { musicTime } from "jukebox_sound"

// The timer of « En cours » (game_rooms/panels/_jukebox_now_playing), worked out like the music itself; redrawn often,
// so that a card sent again by the server (by morphing, which empties it) is right again at once
const REDRAW_MILLISECONDS = 250

const formatTime = (seconds) => {
  const wholeSeconds = Math.floor(seconds)
  return `${Math.floor(wholeSeconds / 60)}:${String(wholeSeconds % 60).padStart(2, "0")}`
}

export default class extends Controller {
  connect() {
    this.redraw()
    this.timer = setInterval(() => this.redraw(), REDRAW_MILLISECONDS)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  redraw() {
    const time = musicTime()
    this.element.textContent = time ? `${formatTime(time.elapsed)} / ${formatTime(time.duration)}` : ""
  }
}
