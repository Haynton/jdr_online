import { Controller } from "@hotwired/stimulus"
import { readMusicVolume, writeMusicVolume } from "jukebox_sound"
import { formatPercent } from "controllers/video_volume_controller"

// The volume of the music of the table in the settings of the game (game_rooms/settings/_music_volume), applied at
// once and kept in this browser
export default class extends Controller {
  static targets = ["slider", "value"]

  connect() {
    this.sliderTarget.value = readMusicVolume()
    this.showValue()
  }

  change() {
    writeMusicVolume(Number(this.sliderTarget.value))
    this.showValue()
  }

  showValue() {
    this.valueTarget.textContent = formatPercent(Number(this.sliderTarget.value))
  }
}
