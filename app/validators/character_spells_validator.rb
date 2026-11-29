# Checks the spells of a player character against what its class and level offer (CharacterSheets::SpellChoices): only
# spells offered, and no more spells in a group (cantrips, prepared spells) than allowed. The browser counts them as an
# aid; the server decides. The spells always prepared (copied by the server, from the subclass) and those of a feat
# (Magic Initiate) count in no group, and a spell is never known twice. A wizard prepares among the spells of its book.
# When the player goes on from the Spells step, and when the character is done, every group is full too, and the book
# (decision of 28 November: one could go on without a spell prepared); never while a draft saves in the background.
# With multiclassing, each class that casts spells is checked on its own spells (CharacterSheets::SpellChoices.all_of),
# as if it were the only one. Errors go on spells, shown at the top of the Spells step
class CharacterSpellsValidator < ActiveModel::Validator
  def validate(character)
    return unless character.pc? && character.game_table

    validate_all_picked(character) if all_picked_checked?(character)
    validate_picks(character) if checked?(character)
  end

  private

  def validate_picks(character)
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

  def all_picked_checked?(character)
    (character.checks_spell_picks && character.going_on) || (character.complete? && character.status_changed?)
  end

  # As many spells in each group of each class as it allows, or as it offers when it offers fewer (for the spells
  # prepared from a book, those written in it); as many in the book as it holds
  def validate_all_picked(character)
    book = character.spellbook_of_class
    add_too_few(character, book.label, [book.size, book.group.spells.size].min - book.keys.size) if book.any?
    spell_classes(character).each do |choices|
      own = choices.own_spells(character.spells)
      choices.groups.each { |group| validate_group_full(character, group, own, book_of(book, choices)) }
    end
  end

  def validate_group_full(character, group, own_spells, book)
    available = book && book.group.key == group.key ? book.keys.size : group.spells.size
    add_too_few(character, group.label, [group.allowed_count, available].min - chosen_count(own_spells, group))
  end

  # The book, when it is the one of this class
  def book_of(book, choices)
    book if book.any? && book.spell_choices.class_option == choices.class_option
  end

  def add_too_few(character, label, missing)
    character.errors.add(:spells, :too_few_spells, group: label, count: missing) if missing.positive?
  end

  def chosen_count(own_spells, group)
    own_spells.count { |spell| !spell[CharacterSheets::FeatSpells::MARK] && group.keys.include?(spell["key"]) }
  end

  # Its first class always (its spells carry no class), then every other class that casts spells
  def spell_classes(character)
    choices = CharacterSheets::SpellChoices.all_of(character)
    choices.any? && !choices.first.other_class? ? choices : [character.spell_choices] + choices
  end

  # Spells chosen for a class it no longer has
  def spells_of_no_class(character)
    mark = CharacterSheets::SpellChoices::CLASS_MARK
    classes = spell_classes(character).map { |choices| choices.mark[mark] }
    character.spells.to_a.select { |spell| spell[mark] && classes.exclude?(spell[mark]) }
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
    return if chosen_count(own_spells, group) <= group.allowed_count

    character.errors.add(:spells, :too_many_spells, group: group.label, count: group.allowed_count)
  end
end
