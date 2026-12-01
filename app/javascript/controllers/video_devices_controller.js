import { Controller } from "@hotwired/stimulus"
import { readVideoDevice, writeVideoDevice } from "video_call_room"

// The camera and the microphone of the video call, in the settings of the game (game_rooms/settings/_video_devices):
// the devices of this computer, read from the browser (no need for LiveKit), listed again when one is plugged in or
// out. The choice is kept in this browser and told to the call (writeVideoDevice), which changes its device at once.
// A device chosen before and now unplugged falls back on « Par défaut ». Listed again once the call is joined (the
// browser names its devices only once they are allowed)
export default class extends Controller {
  static targets = ["line", "list", "unnamedHint"]

  connect() {
    if (!navigator.mediaDevices?.enumerateDevices) return

    this.lineTargets.forEach((line) => { line.hidden = false })
    this.listDevices = () => this.showDevices()
    navigator.mediaDevices.addEventListener("devicechange", this.listDevices)
    this.showDevices()
  }

  disconnect() {
    navigator.mediaDevices?.removeEventListener("devicechange", this.listDevices)
  }

  // Kept even when the call cannot take the device (unplugged, refused): the call keeps its device, the list says it
  async choose({ currentTarget }) {
    try {
      await writeVideoDevice(currentTarget.dataset.kind, currentTarget.value)
    } catch {
      this.showDevices()
    }
  }

  async showDevices() {
    const devices = await navigator.mediaDevices.enumerateDevices()
    this.listTargets.forEach((list) => fillList(list, devices.filter((device) => device.kind === list.dataset.kind)))
    // Before the camera and the microphone are allowed, the browser hides the names of the devices
    this.unnamedHintTarget.hidden = devices.every((device) => device.label)
  }
}

function fillList(list, devices) {
  const chosen = readVideoDevice(list.dataset.kind)
  const options = devices.filter((device) => device.deviceId && device.deviceId !== "default")
                         .map((device, index) => deviceOption(device, index, list.dataset.unnamedLabel))
  list.replaceChildren(new Option(list.dataset.defaultLabel, ""), ...options)
  list.value = options.some((option) => option.value === chosen) ? chosen : ""
}

function deviceOption(device, index, unnamedLabel) {
  return new Option(device.label || `${unnamedLabel} ${index + 1}`, device.deviceId)
}
