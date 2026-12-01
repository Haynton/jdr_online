# The rows of cards of the Spells step (game_tables/character_steps/spells/_cards): the spells always prepared, those of
# each group of the class (the cantrips, the prepared spells; for a wizard, its spellbook then the spells it prepares
# among those written, two tabs: decision of 28 November, a box « Préparé » under each card did not fit), then one per
# feat of its
# origin that gives spells (Magic Initiate, decision of 28 November: CharacterFeatSpellPicks). The first row of the
# class stays on top; the others share the row under it, one at a time, chosen by their names (decision: the page
# keeps two rows). Each row counts what it asks (counters: one per kind of spell, a slot each in the hand)
module CharacterSheets
  module CharacterSheets::SpellCardRowsHelper
    SCOPE = SpellCardsHelper::SCOPE
    # A row: key (its id), title, hint, its spells in their order, the group of the class it shows (the tag of the level
    # on a card), the spellbook (the row where spells are written in it), from_book (the row of the spells prepared from
    # it: only those written show), given (ticked and disabled), known (the spells a feat gives already: given cards),
    # counters, and for a feat its source and what it picked
    SpellCardRow = Data.define(:key, :title, :hint, :spells, :group, :book, :from_book, :given, :known, :counters,
                               :feat)
    # What a row counts: a kind of spell (count_for: pick, prepared, cantrips, spell), how many, how many picked; row:
    # the key of its row, whose cards it counts
    SpellCounter = Data.define(:key, :row, :count_for, :allowed, :label, :chosen)

    # in_game: « Changer mes sorts » of the game room (decision of 1 December, D&D rules): the spells of one class
    # (choices: its tab), never those of a feat (they change at a level gained, LevelUpFeatSpellSwaps), and for a wizard
    # no row of the book (a spell is written in it by its copy, game_tables/spell_choices/_spellbook_copy): only the
    # spells written in it, to prepare
    def spell_card_rows(character, choices: character.spell_choices, in_game: false)
      decks = in_game ? [] : character.feat_spell_decks
      rows = []
      rows << always_prepared_row(choices.always_prepared) if choices.always_prepared.any?
      rows += choices.groups.flat_map { |group| class_spell_rows(character, group, decks, in_game: in_game) }
      rows + decks.map { |deck| feat_spell_row(character, deck) }
    end

    # The name of the box of a card in its row, what it counts for, whether it is ticked: [name, count_for, checked].
    # A spell given (always prepared, or by a feat elsewhere) has no name: ticked, disabled, never sent
    def spell_card_box(row, spell, character)
      return [nil, nil, true] if row.given || row.known.key?(spell.key)
      return feat_card_box(row, spell) if row.feat
      return spellbook_card_box(row, spell, character) if row.book || row.from_book

      ["character[spell_keys][]", "pick", spell_picked_for_class?(character, spell)]
    end

    # Picked for its class: a spell its feat gives (marked) is in the row of that feat
    def spell_picked_for_class?(character, spell)
      character.spells.any? { |chosen| chosen["key"] == spell.key && !chosen[FeatSpells::MARK] }
    end

    # « 1/2 »: the spells picked in a row out of those it asks, every kind counted (spell_hand_controller.js#countOf)
    def spell_row_count(row)
      "#{row.counters.sum(&:chosen)}/#{row.counters.sum(&:allowed)}"
    end

    # [["0", "Sorts mineurs"], ["1", "Niv. 1"]]: the levels a row holds, when it holds several
    def spell_row_levels(row)
      levels = row.spells.map(&:level).uniq.sort
      return [] if levels.size < 2

      levels.map do |level|
        [level.to_s, level.zero? ? t("#{SCOPE}.cantrip") : t("#{SCOPE}.level_short", level: level)]
      end
    end

    # « 2 à choisir », « Sorts mineurs (2) : 2 à choisir » for a row that counts several kinds (a feat)
    def spell_counter_text(counter)
      [counter.label, spell_cards_left(counter.chosen, counter.allowed)].compact.join(" : ")
    end

    def spell_counter_data(counter)
      spell_cards_status_data(counter.allowed).merge(
        count_for: counter.count_for, row: counter.row, slots: counter.key,
        prefix: ("#{counter.label} : " if counter.label), invalid: ("" if counter.chosen > counter.allowed)
      ).compact
    end

    # The spells of the group picked by the character (its spells of a feat apart)
    def spell_cards_chosen_count(character, group, book: nil)
      return book.keys.size if book

      character.spells.count { |spell| !spell[CharacterSheets::FeatSpells::MARK] && group.keys.include?(spell["key"]) }
    end

    def spell_cards_status_data(allowed)
      { spell_hand_target: "status", allowed: allowed,
        left_one: t("#{SCOPE}.left", count: 1), left_other: t("#{SCOPE}.left.other", count: "__COUNT__"),
        full: t("#{SCOPE}.full"), over: t("#{SCOPE}.over", chosen: "__CHOSEN__", allowed: "__ALLOWED__") }.compact
    end

    private

    def always_prepared_row(always_prepared)
      SpellCardRow.new(key: "always_prepared", title: t("#{SpellChoicesHelper::SCOPE}.always_prepared"),
                       hint: always_prepared_spells_hint(always_prepared), spells: always_prepared.entries, group: nil,
                       book: nil, from_book: nil, given: true, known: {}, counters: [], feat: nil)
    end

    # The spells the feats picked here already are not given cards of the class: they are picked on this page. The
    # group a spellbook prepares from gives two rows: the book first, then the spells prepared from it
    def class_spell_rows(character, group, decks, in_game: false)
      book = character.spellbook_of_class
      book = nil unless book.any? && book.group.key == group.key
      return [prepared_from_book_row(character, group, book)] if book && in_game

      row = class_spell_row(character, group, decks, book)
      book ? [spellbook_row(row, book), row] : [row]
    end

    def class_spell_row(character, group, decks, book)
      counter = SpellCounter.new(key: group.key, row: group.key, count_for: book ? "prepared" : "pick",
                                 allowed: group.allowed_count, label: nil,
                                 chosen: spell_cards_chosen_count(character, group))
      SpellCardRow.new(key: group.key, title: group.label, hint: spell_group_hint(group),
                       spells: in_level_order(group.spells), group: group, book: nil, from_book: book,
                       given: false, known: class_spells_known_elsewhere(character, decks), counters: [counter],
                       feat: nil)
    end

    # In the game room, a wizard prepares among the spells written in its book only: the others are not offered, and
    # the row is one to pick from like any other (its packet in the hand: there is no packet of the book here)
    def prepared_from_book_row(character, group, book)
      row = class_spell_row(character, group, [], nil)
      row.with(spells: row.spells.select { |spell| book.include?(spell.key) })
    end

    def class_spells_known_elsewhere(character, decks)
      picked_here = decks.flat_map { |deck| Array(deck.picks["cantrips"]) + Array(deck.picks["spell"]) }
      character.feat_spells.known_elsewhere(except: FeatSpells::CLASS_SOURCE).except(*picked_here)
    end

    def feat_spell_row(character, deck)
      offer = character.feat_spells.offer(deck.list)
      SpellCardRow.new(key: "feat_#{deck.source}", title: t("game_tables.character_steps.feat_cards.with_list",
                                                            feat: deck.feat.name, list: deck.list),
                       hint: feat_spell_row_hint(character, deck), spells: offer.cantrips + offer.spells, group: nil,
                       book: nil, from_book: nil, given: false, known: {}, counters: feat_spell_counters(deck),
                       feat: deck)
    end

    def feat_spell_counters(deck)
      [["cantrips", deck.settings["cantrips"], Array(deck.picks["cantrips"]).size],
       ["spell", deck.settings["level_one"], Array(deck.picks["spell"]).size]].filter_map do |kind, allowed, chosen|
        next unless allowed.to_i.positive?

        # Short, beside the marks of the strip: « Mineurs », « Niv. 1 »
        label = kind == "cantrips" ? t("#{SCOPE}.cantrips_short") : t("#{SCOPE}.level_short", level: 1)
        SpellCounter.new(key: "feat_#{deck.source}_#{kind}", row: "feat_#{deck.source}", count_for: kind,
                         allowed: allowed.to_i, label: label, chosen: chosen)
      end
    end

    # By level, in the order they came within a level (the levels of the prepared spells follow each other)
    def in_level_order(spells)
      spells.each_with_index.sort_by { |spell, position| [spell.level, position] }.map(&:first)
    end
  end
end
