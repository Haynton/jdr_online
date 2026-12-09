import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { tableLanguageHeaders } from "table_language"

// The window of the conditions (game_rooms/_conditions_dialog), written once in the room: « Ajouter un état » on the
// card of a fighter opens it for that fighter (fighter-card:open-conditions) and it takes the focus. A condition that
// has a source (frightened, grappled) asks first who gives it, among the fighters of the strip copied at that moment
// (game_rooms/_condition_sources), never the fighter itself. Saved by the server, which answers with the list of
// the conditions of that fighter
const SOURCES_ID = "game-room-condition-sources"

export default class extends Controller {
  static targets = ["title", "list", "sourceStep", "sourceTitle", "sources"]
  static values = { title: String }

  open({ detail: { name, characterId, url, opener } }) {
    this.url = url
    this.opener = opener
    this.characterId = String(characterId)
    this.titleTarget.textContent = this.titleValue.replace("__NAME__", name)
    this.showConditionList()
    this.element.showModal()
    this.element.focus()
  }

  pickCondition(event) {
    const { key, hasSource, label } = event.params
    if (!hasSource) return this.save(key)

    this.pickedKey = key
    this.sourceTitleTarget.textContent = this.sourceTitleTarget.dataset.template.replace("__LABEL__", label)
    this.copyTheSources()
    this.listTarget.hidden = true
    this.sourceStepTarget.hidden = false
    this.sourceStepTarget.querySelector("button")?.focus()
  }

  copyTheSources() {
    const template = document.getElementById(SOURCES_ID)
    this.sourcesTarget.replaceChildren(...(template ? template.content.cloneNode(true).children : []))
    this.sourcesTarget.querySelectorAll("[data-character-id]").forEach((source) => {
      source.closest("li").hidden = source.dataset.characterId === this.characterId
    })
  }

  pickSource(event) {
    this.save(this.pickedKey, event.params.characterId)
  }

  showConditionList() {
    this.listTarget.hidden = false
    this.sourceStepTarget.hidden = true
  }

  async save(key, sourceId) {
    this.close()
    const body = new FormData()
    body.append("key", key)
    if (sourceId) body.append("source_id", sourceId)
    const headers = {
      "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content,
      Accept: "text/vnd.turbo-stream.html",
      ...tableLanguageHeaders()
    }
    const response = await fetch(this.url, { method: "POST", body, headers }).catch(() => null)
    if (response?.ok) Turbo.renderStreamMessage(await response.text())
  }

  close() {
    this.element.close()
    this.opener?.focus({ focusVisible: false })
  }

  // A click on the backdrop reaches the <dialog> itself; a click inside lands on its content
  closeOnBackdrop(event) {
    if (event.target === this.element) this.close()
  }
}
