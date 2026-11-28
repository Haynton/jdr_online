# The book of a wizard on the step of the spells (CharacterSheets::Spellbook), a tab of its own before the spells it
# prepares (decision of 28 November): its count in its tab, and in its gold line with the spells prepared from it
# (« Grimoire : 10/10 dont 6/6 préparés »), and in the hand, its packet. Apart from
# CharacterSheets::SpellCardRowsHelper, the rows of every part
module CharacterSheets
  module SpellbookCardsHelper
    BOOK_TEXT = "#{SpellCardsHelper::SCOPE}.book".freeze

    def spell_cards_book_text(row, character)
      t(BOOK_TEXT, label: row.book.label, chosen: row.book.keys.size, allowed: row.book.size,
                   prepared: spell_cards_chosen_count(character, row.group), prepared_allowed: row.group.allowed_count)
    end

    # prepared_row: the row of the spells prepared from the book (its key, the key of the group)
    def spell_cards_book_status_data(book, row)
      { spell_hand_target: "bookStatus", allowed: book.size, row: row.key, prepared_row: row.group.key,
        template: t(BOOK_TEXT, label: book.label, chosen: "__CHOSEN__", allowed: "__ALLOWED__",
                               prepared: "__PREPARED__", prepared_allowed: "__PREPARED_ALLOWED__") }
    end

    # A card of the row of the spells prepared from the book whose spell is not written in it: hidden ("" sets the
    # attribute, nil leaves it out)
    def spell_card_not_written(row, spell)
      "" if row.from_book && !row.from_book.include?(spell.key)
    end

    # The box of a card of the book (written in it) or of the row of the spells prepared from it: [name, count_for,
    # checked], as SpellCardRowsHelper#spell_card_box
    def spellbook_card_box(row, spell, character)
      return ["character[spellbook_keys][]", "book", row.book.include?(spell.key)] if row.book

      ["character[spell_keys][]", "prepared",
       row.from_book.include?(spell.key) && spell_picked_for_class?(character, spell)]
    end

    # The row of the book, before the row of the spells prepared from it: the same spells, written in the book
    def spellbook_row(prepared_row, book)
      prepared_row.with(key: "#{prepared_row.key}_book", title: book.label, hint: book.help, book: book, from_book: nil,
                        counters: [])
    end

    # The packets of the hand: the rows that ask spells, the book of a wizard in place of the spells prepared from it
    def spell_hand_rows(rows)
      rows.select { |row| (row.counters.any? || row.book) && !row.from_book }
    end

    # The count in the tab of a part: what it asks, or for the book the spells written in it
    def spell_part_count(row)
      row.book ? "#{row.book.keys.size}/#{row.book.size}" : spell_row_count(row)
    end
  end
end
