# The spells of a player's character: those it chose (characters.spells), and the spellbook of a class that has one
# (decision of 27 November, SRD 5.2.1: the wizard): the level 1+ spells it knows, copied (characters.spellbook), among
# which its spells are prepared (CharacterSheets::Spellbook)
module CharacterSpellbook
  extend ActiveSupport::Concern

  # The spells this character may choose: its class, its level (CharacterSheets::SpellChoices)
  def spell_choices
    CharacterSheets::SpellChoices.new(self)
  end

  # A copy of each spell chosen (decision: the catalog changing never changes a character), and of those its options
  # always prepare and its feats give. A key not offered stays as a bare key, refused by CharacterSpellsValidator.
  # With multiclassing, the spells of one class only (class_option: a class after the first one), those of the others
  # kept
  def choose_spells(spell_keys, class_option: nil)
    choices = spell_choices_of(class_option)
    chosen_spells = spell_keys.to_a.compact_blank.uniq.map do |spell_key|
      choices.copy_of(spell_key) || { "key" => spell_key }.merge(choices.mark)
    end
    others = spells.to_a - choices.own_spells(spells)
    given = choices.other_class? ? [] : feat_spells.copies
    self.spells = others + chosen_spells + choices.always_prepared_copies + given
  end

  # The spells a class of the character offers (its first class by default)
  def spell_choices_of(class_option)
    class_option.present? ? CharacterSheets::SpellChoices.new(self, class_option: class_option) : spell_choices
  end

  # Every class of the character that casts spells (CharacterSheets::SpellChoices.all_of)
  def spell_choices_by_class
    CharacterSheets::SpellChoices.all_of(self)
  end

  # The book of the class that has one, its first class or another (multiclassing)
  def spellbook_of_class
    with_book = spell_choices_by_class.find { |choices| choices.spellcasting["spellbook"].present? }
    CharacterSheets::Spellbook.new(self, spell_choices: with_book || spell_choices)
  end

  # The spells written in its spellbook, for a class that has one (a copy of each); nothing for another class
  def choose_spellbook(spellbook_keys)
    book = spellbook_of_class
    self.spellbook = book.any? ? book.copies_of(spellbook_keys) : []
  end

  # A class changed drops the spells its book can no longer hold, and the whole book of a class without one. A class
  # with a book prepares only from it: the spells prepared for the class before (a wizard after a cleric), not in the
  # book, go too, else the step of the class could not go on (decision of 28 November); the player picks again at the
  # step of the spells
  def keep_offered_spellbook
    book = spellbook_of_class
    self.spellbook = book.any? ? spellbook.select { |spell| book.group.keys.include?(spell["key"]) } : []
    drop_prepared_outside_spellbook
  end

  # A spell taken out of the book is no longer prepared (decision of 28 November: unticking the book undoes what was
  # prepared from it, on the page as on the server, never a refusal)
  def drop_prepared_outside_spellbook
    book = spellbook_of_class
    self.spells = spells.to_a - book.prepared_outside if book.any?
  end
end
