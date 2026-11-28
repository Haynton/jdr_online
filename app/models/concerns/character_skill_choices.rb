# The skills a character picks, and their check when the table limits them to what the class offers
# (GameTable#limit_skill_choices, step Settings): only on the step that asks the skills (CharacterSkillChoicesValidator)
module CharacterSkillChoices
  extend ActiveSupport::Concern

  included do
    # Set by a step that asks the skills (fill_step): only there are they checked, so that a class changed on another
    # step never stops that step
    attr_accessor :checks_skill_choices

    validates_with CharacterSkillChoicesValidator
    validates_with CharacterExpertiseValidator
  end

  # Whether the skills ticked still fit what the options picked offer, all of them picked, with their expertise: checked
  # on their step, and again when the character is completed (a class changed after that step let other skills through,
  # and the summary did not check them)
  def skill_choices_still_fit?
    self.checks_skill_choices = self.going_on = true
    [CharacterSkillChoicesValidator, CharacterExpertiseValidator].each { |validator| validator.new.validate(self) }
    errors.none? { |error| error.attribute.to_s.start_with?("sheet.") }
  ensure
    self.checks_skill_choices = self.going_on = false
  end

  def skill_choices
    CharacterSheets::SkillChoices.new(fields: sheet_fields, sheet: sheet,
                                      granted: Array(feats).flat_map { |entry| Array(entry["skills"]) } +
                                               option_skill_keys)
  end

  # What its options and feats give stays ticked (the rules of the game: a barbarian always has its saving throw of
  # Strength; decision of 28 November: no setting to change it, a house rule the rules do not have); an expertise stays
  def keep_given_ticked
    given = skill_choices.given_by.keys + feat_list.skill_keys
    self.sheet = sheet.merge(given.index_with { |key| FieldTypes::Bonus.expertise?(sheet[key]) ? sheet[key] : true })
  end

  # A box the player cannot untick: given by an option or a feat (keep_given_ticked)
  def given_locked?(field_key)
    skill_choices.given_by.key?(field_key) || feat_list.skill_keys.include?(field_key) ||
      option_skill_keys.include?(field_key)
  end
end
