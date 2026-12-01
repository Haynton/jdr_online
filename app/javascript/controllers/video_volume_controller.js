import { Controller } from "@hotwired/stimulus"
import { readCallVolume, readPersonVolume, writeCallVolume, writePersonVolume } from "video_call_room"

// The volumes of the video call in the settings of the game (game_rooms/settings/_video_volume): the volume of the
// call, then each person's (a slider with data-identity), applied at once to the call and kept in this browser. Each
// value written beside its slider in the way of the page (« 80 % », « 80% »). The menu of a place changes the same
// volume of a person: both say so by game-room-video-volume:change
export default class extends Controller {
  static targets = ["slider"]

  connect() {
    this.element.hidden = false
    this.refresh()
  }

  change({ currentTarget }) {
    const percent = Number(currentTarget.value)
    const identity = currentTarget.dataset.identity
    if (identity) {
      writePersonVolume(identity, percent)
    } else {
      writeCallVolume(percent)
    }
    showValue(currentTarget)
  }

  refresh() {
    this.sliderTargets.forEach((slider) => {
      const identity = slider.dataset.identity
      slider.value = identity ? readPersonVolume(identity) : readCallVolume()
      showValue(slider)
    })
  }
}

function showValue(slider) {
  slider.parentElement.querySelector("output").textContent = formatPercent(Number(slider.value))
}

export function formatPercent(percent) {
  return new Intl.NumberFormat(document.documentElement.lang || undefined, { style: "percent" }).format(percent / 100)
}
