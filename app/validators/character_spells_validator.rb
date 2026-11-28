# Checks the spells of a player character against what its class and level offer (CharacterSheets::SpellChoices): only
# spells offered, and no more spells in a group (cantrips, prepared spells) than allowed. The browser counts them as an
# aid; the server decides. The spells always prepared (copied by the server, from the subclass) and those of a feat
# (Magic Initiate) count in no group, and a spell is never known twice. A wizard prepares among the spells of its book.
# Errors go on spells, shown at the top of the Spells step. With multiclassing, each class that casts spells is checked
# on its own spells (CharacterSheets::SpellChoices.all_of), as if it were the only one
class CharacterSpellsValidator < ActiveModel::Validator
  def validate(character)
    return unless checked?(character)

    refused = spell_classes(character).flat_map do |choices|
      own = choices.own_spells(character.spells)
      choices.groups.each { |group| validate_group_size(character, group, own) }
      own.reject { |spell| given?(spell) || choices.group_of(spell["key"]) }
    end
    refused += spells_of_no_class(character)
    character.errors.add(:spells, :spell_not_offered, count: refused.size) if refused.any?
    validate_known_once(character)
    validate_spellbook(character)
  end

  private

  # Its first class always (its spells carry no class), then every other class that casts spells
  def spell_classes(character)
    choices = CharacterSheets::SpellChoices.all_of(character)
    choices.any? && !choices.first.other_class? ? choices : [character.spell_choices] + choices
  end

  # Spells chosen for a class it no longer has
  def spells_of_no_class(character)
    classes = spell_classes(character).map { |choices| choices.mark[CharacterSheets::SpellChoices::CLASS_MARK] }
    character.spells.select { |spell| spell[CharacterSheets::SpellChoices::CLASS_MARK] && classes.exclude?(spell[CharacterSheets::SpellChoices::CLASS_MARK]) }
  end

  def checked?(character)
    character.pc? && character.game_table && (character.spells.present? || character.spellbook.present?)
  end

  # Copied by the server, never picked in a group: always prepared by an option, or given by a feat
  def given?(spell)
    spell["always_prepared"] || spell[CharacterSheets::FeatSpells::MARK]
  end

  # The spells written in the book of a wizard, and those prepared among them (CharacterSheets::Spellbook)
  def validate_spellbook(character)
    book = character.spellbook_of_class
    return unless book.any?

    book.errors.each { |type, options| character.errors.add(:spells, type, **options) }
  end

  # A spell known twice (picked for its class and given by a feat) wastes a pick
  def validate_known_once(character)
    copies_by_key = character.spells.group_by { |spell| spell["key"] }.values
    copies_by_key.select { |copies| copies.size > 1 }.each do |copies|
      character.errors.add(:spells, :spell_known_twice, spell: copies.first["name"])
    end
  end

  def validate_group_size(character, group, own_spells)
    chosen_count = own_spells.count do |spell|
      !spell[CharacterSheets::FeatSpells::MARK] && group.keys.include?(spell["key"])
    end
    return if chosen_count <= group.allowed_count

    character.errors.add(:spells, :too_many_spells, group: group.label, count: group.allowed_count)
  end
end
