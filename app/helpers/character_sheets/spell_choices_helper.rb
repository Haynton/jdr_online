# What is said of a spell to choose (CharacterSheets::SpellChoices), on its card and in its details: its summary line,
# its tags, its components, the name the search compares; and the hints of the groups. The cards themselves:
# SpellCardsHelper, SpellCardRowsHelper
module CharacterSheets
  module CharacterSheets::SpellChoicesHelper
    SCOPE = "game_tables.character_steps.spell_choices".freeze

    # "Évocation · Action · 36 mètres · Instantanée". A reaction keeps only its first words ("Réaction"): its trigger
    # is in the details (spell_casting_trigger), the card keeps its height
    def spell_summary_line(spell)
      casting_time = spell.properties["casting_time"].to_s.split(",").first
      range, duration = spell.properties.values_at("range", "duration")
      [spell.properties["school"], casting_time, range, duration].compact_blank.join(" · ")
    end

    # "Réaction, quand un jet d'attaque vous touche...": the whole casting time when it says more than the card
    def spell_casting_trigger(spell)
      casting_time = spell.properties["casting_time"].to_s
      casting_time if casting_time.include?(",")
    end

    # Concentration, Ritual: what changes how the spell is cast
    def spell_tags(spell)
      %w[concentration ritual].select { |property| spell.properties[property] }
                              .map { |property| t("#{SCOPE}.#{property}") }
    end

    # "V, S, M (une pincée de suie et de sel)"
    def spell_components(spell)
      components = spell.properties["components"].to_a.join(", ")
      material = spell.properties["material"]
      material ? "#{components} (#{material})" : components
    end

    # What the group is (its help, in the words of the template), then when its spells can be changed during the game
    # (its changes: a cantrip per level gained; the prepared spells after a long rest or per level, by class)
    def spell_group_hint(group)
      [group.help, (t("#{SCOPE}.changes.#{group.changes}") if group.changes)].compact_blank.join(" ")
    end

    # The name without accents nor capitals, which the search compares with what is typed
    def spell_search_name(spell)
      I18n.transliterate(spell.name).downcase
    end

    # "Donnés par Domaine de la Vie : ils ne comptent pas dans vos sorts à choisir."
    def always_prepared_spells_hint(always_prepared)
      t("#{SCOPE}.always_prepared_hint", sources: always_prepared.sources.to_sentence)
    end
  end
end
