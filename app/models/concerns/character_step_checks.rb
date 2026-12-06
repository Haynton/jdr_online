# What the validations of a draft check because of the step being saved (Character#fill_step): its required fields,
# its name, and whether the player goes on. A draft saved in the background checks none of what is still missing
module CharacterStepChecks
  extend ActiveSupport::Concern

  included do
    # The fields that must be filled in the step being saved ("required": the class, the species...),
    # checked by CharacterSheetValidator
    attr_accessor :required_sheet_fields
    # Set when the player goes on (Continue on a step, the summary), never by a draft saved in the background: only
    # then is what is still missing refused (skills to pick, equipment to choose), never what the player is picking
    attr_accessor :going_on
    # Set by the step that asks the name
    attr_accessor :checks_name
    # Set by the step that chooses the spells: going on, every group must be full (CharacterSpellsValidator)
    attr_accessor :checks_spell_picks

    # The step that asks the name refuses to go on without it (decision of 28 November); a draft saved meanwhile waits
    validates :name, presence: true, if: -> { draft? && going_on && checks_name }
  end

  # What the validations check because of this step: its name, its required fields, its scores, its skills
  def note_checks_of(step)
    self.checks_name = step.asks_name
    self.required_sheet_fields = step.required_fields
    self.checks_ability_method = step.fields.any? { |field| field["type"] == "ability" }
    self.checks_skill_choices = step.field_keys.intersect?(skill_choices.skill_keys | skill_choices.givable_keys)
  end
end
