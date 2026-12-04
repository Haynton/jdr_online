import { Controller } from "@hotwired/stimulus"

// The window « Sorts » (game_tables/board_tokens/spell_casts/new): a spell of level 1 or more shows the slots that may
// cast it (its level or higher, one left at least), the lowest one chosen; a cantrip needs none. « Lancer » goes once
// the spell has what it needs. A spell that needs concentration shows that it ends the one held (warning)
export default class extends Controller {
  static targets = ["slots", "slot", "submit", "warning"]

  choose(event) {
    const { level, concentration } = event.target.dataset
    const spellLevel = Number(level)
    const usable = this.slotTargets.filter((slot) => this.canCast(slot, spellLevel))
    this.slotTargets.forEach((slot) => {
      slot.disabled = !usable.includes(slot)
      slot.checked = slot === usable[0]
    })
    if (this.hasSlotsTarget) this.slotsTarget.hidden = spellLevel === 0
    if (this.hasWarningTarget) this.warningTarget.hidden = concentration !== "true"
    this.submitTarget.disabled = spellLevel > 0 && usable.length === 0
  }

  canCast(slot, spellLevel) {
    return spellLevel > 0 && Number(slot.dataset.level) >= spellLevel && Number(slot.dataset.left) > 0
  }
}
