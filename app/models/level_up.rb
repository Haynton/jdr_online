# A player's character reaching the level the game master gave it (characters.level_up_to, decision of 26 November), in
# a window of the game room: only the choices that level asks. Its hit points, by the average or a roll of the hit die
# (the way of the table, or the player's when the table leaves it to them); its subclass when the level reaches it; at a
# level that improves the abilities, a feat (LevelUpFeat: the improvement by default); the expertise its class gives at
# that level; a spell of a feat replaced, if the player wants (LevelUpFeatSpellSwaps). The new spells and weapon
# masteries are picked afterwards, in « Changer mes sorts » and « Changer mes maîtrises ». With multiclassing
# (decision of 28 November), the class the level is taken in (class_option: its own classes, or another whose
# prerequisites it meets, CharacterSheets::MulticlassOptions), and the skill a new class gives
# (multiclass_skill_keys). A form object, its errors under each choice; CharacterSheets::LevelUpApplier makes the change
class LevelUp
  include ActiveModel::Model
  include LevelUpChoices
  include LevelUpFeat
  include LevelUpFeatSpellSwaps
  include LevelUpSpellbook

  attr_reader :character, :level, :expertise_keys, :class_choices, :skill_keys
  attr_accessor :hit_point_choice, :subclass, :class_option

  validate :class_option_offered
  validate :hit_point_choice_offered
  validate :subclass_offered, if: :subclass_field
  validate :expertise_allowed, if: -> { expertise_count.positive? }
  validate :class_choices_picked, if: -> { class_choice_groups_to_pick.any? }
  validate :skills_picked, if: -> { skill_count.positive? }
  validate :multiclass_skills_picked, if: -> { multiclass_skill_count.positive? }

  def initialize(character:, **attributes)
    @character = character
    @level = character.level_up_to
    @ability_increases = {}
    @class_choices = {}
    @feat_skill_keys = []
    @expertise_keys = []
    @skill_keys = []
    super(**attributes)
    self.hit_point_choice ||= hit_point_choices.first
    self.feat_key ||= default_feat_key if feat_level?
  end

  # The names of its fields in the window, and the start of their ids (CreationFeat has its own, on the step « Dons »)
  def form_name
    "level_up"
  end

  def dom_prefix
    "level_up"
  end

  def expertise_keys=(keys)
    @expertise_keys = Array(keys).compact_blank.uniq
  end

  # The options ticked by group (a hidden empty value lets every box be unticked)
  def class_choices=(picks)
    @class_choices = picks.to_h.to_h { |group, keys| [group.to_s, Array(keys).compact_blank] }
  end

  def skill_keys=(keys)
    @skill_keys = Array(keys).compact_blank.uniq
  end

  def multiclass_skill_keys
    @multiclass_skill_keys || []
  end

  def multiclass_skill_keys=(keys)
    @multiclass_skill_keys = Array(keys).compact_blank.uniq
  end

  # The skills to tick: those of the subclass picked only (another one's, sent without JavaScript, are left out), and
  # those of a class it takes for the first time
  def chosen_skill_keys
    (skill_count.positive? ? skill_keys : []) + (multiclass_skill_count.positive? ? multiclass_skill_keys : [])
  end

  # Its improvements are read at its level in the class it takes this level in
  def improvement_level
    class_level
  end

  def save
    return false unless valid?

    CharacterSheets::LevelUpApplier.new(self).call
  end

  private

  def class_option_offered
    return if class_option.blank? || CharacterSheets::MulticlassOptions.new(character).allowed?(class_option)

    errors.add(:class_option, :inclusion)
  end

  def multiclass_skills_picked
    candidates = multiclass_skill_candidates.pluck("key")
    return if multiclass_skill_keys.size == multiclass_skill_count && (multiclass_skill_keys - candidates).empty?

    errors.add(:multiclass_skill_keys, :not_picked, count: multiclass_skill_count)
  end

  def hit_point_choice_offered
    return if hit_point_choices.empty? || hit_point_choices.include?(hit_point_choice)

    errors.add(:hit_point_choice, :inclusion)
  end

  def subclass_offered
    errors.add(:subclass, :inclusion) unless subclass_options.map(&:last).include?(subclass)
  end

  # Every group with new options gets as many as it gives at this level, each one the character may take
  def class_choices_picked
    future = future_character
    CharacterClassChoicesValidator.new.validate(future)
    future.errors.full_messages_for(:class_choices).each { |message| errors.add(:class_choices, message) }
    class_choice_groups_to_pick.each do |group|
      next if Array(class_choices[group.key]).size == group.allowed_count

      errors.add(:class_choices, :not_picked, group: group.label, count: group.allowed_count)
    end
  end

  def skills_picked
    return if skill_keys.size == skill_count && (skill_keys - skill_candidates.pluck("key")).empty?

    errors.add(:skill_keys, :not_picked, count: skill_count)
  end

  def expertise_allowed
    candidates = expertise_candidates.pluck("key")
    return if expertise_keys.size == expertise_count && (expertise_keys - candidates).empty?

    errors.add(:expertise_keys, :not_picked, count: expertise_count)
  end
end
