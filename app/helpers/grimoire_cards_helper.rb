# The rows of cards of the grimoire of the table (game_tables/grimoires/show; decision of Anthony, 6 December): every
# spell of the table, one row a level, by name, as rows of the Spells step (CharacterSheets::SpellCardRowsHelper),
# with nothing to count and nothing given
module GrimoireCardsHelper
  def grimoire_spell_card_rows(game_table)
    spells = Catalogs::TableCatalog.new(game_table).entries("spell").sort_by { |spell| [spell.level, spell.name] }
    spells.group_by(&:level).map do |level, spells_of_level|
      CharacterSheets::SpellCardRowsHelper::SpellCardRow.new(
        key: "level_#{level}", title: grimoire_level_title(level), hint: nil, spells: spells_of_level, group: nil,
        book: nil, from_book: nil, given: false, known: {}, counters: [], feat: nil
      )
    end
  end

  private

  def grimoire_level_title(level)
    return t("game_tables.grimoires.show.cantrips") if level.zero?

    t("#{CharacterSheets::SpellCardsHelper::SCOPE}.level", level: level)
  end
end
