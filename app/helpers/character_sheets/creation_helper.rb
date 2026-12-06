# The pages of the creation of a character in steps (GameTables::CharacterStepsController): its steps, the buttons,
# the summary. The frame around them: layouts/character_creation, CharacterSheets::CreationFrameHelper
module CharacterSheets
  module CreationHelper
    # Each step with its number, its state for the step being filled in, and its page once reached (the rail,
    # game_tables/character_steps/_rail). On a step with a form, following a step saves the form first (saves_form,
    # save_before_leaving_controller.js)
    def character_band_steps(character, current_step)
      steps = character.creation_steps.all
      current_index = steps.index(current_step)
      steps.each_with_index.map do |step, index|
        path = (character_step_link(character, step) if index != current_index)
        { key: step.key, number: index + 1, label: character_step_label(step), state: step_state(index, current_index),
          path: path, saves_form: path.present? && !current_step.summary? }
      end
    end

    # The name given by the template; the summary, and the single step of a template without steps, are named by the app
    def character_step_label(step)
      step.label || t("game_tables.character_steps.steps.#{step.key}")
    end

    # Whether the step grows while the player chooses (the feat of the species, the spells): centered when the page
    # opens, then its spacer keeps its height (show, settled_spacer_controller.js)
    def character_step_grows?(step)
      step.behaviors.any?(&:grows_while_choosing?)
    end

    # What the live calculation reads beside the fields of the page: the values of the other steps, the effects of the
    # lists, and what the server worked out (modifiers, bonuses), for the fields that are not on this page
    # save-before-leaving: a step of the band sends the form first (save_before_leaving_controller.js); autosave: the
    # step is saved in the background while it is filled, and when the page is left (autosave_controller.js)
    def character_sheet_form_data(character, computed, step)
      { controller: "character-sheet save-before-leaving autosave",
        action: "input->character-sheet#recompute change->character-sheet#recompute " \
                "formdata->character-sheet#sendTypedScores input->autosave#saveSoon change->autosave#save " \
                "submit->autosave#cancel",
        autosave_url_value: draft_game_table_character_step_path(character.game_table, step.key),
        character_sheet_level_thresholds_value: character.game_table.level_thresholds.to_json,
        character_sheet_sheet_value: character.sheet.to_json,
        character_sheet_effects_value: choice_effects(character.sheet_fields).to_json,
        character_sheet_refinements_value: choice_refinements(character.sheet_fields).to_json,
        character_sheet_calculated_value: computed.merge(calculated_on_the_page(character)).to_json }
    end

    # What the twins of the rules read besides the values: the rolls of the hit dice, the points of the level feats
    def calculated_on_the_page(character)
      { hit_point_rolls: character.hit_point_rolls_for_rules,
        ability_increases: character.feat_play_values[:ability_increases].to_h }
    end

    # The fields drawn by the sections of a step page: not those marked summary_only (the save DC and the attack of the
    # spells, decision) or internal (the starting gold), nor the starting equipment, drawn by its own tab
    # (equipment_choices)
    def step_page_fields(step)
      step.fields.reject { |field| field["summary_only"] || field["internal"] || field["type"] == "equipment_option" }
    end

    # A step that only names the character (identity, the first one): its picture, square, beside the name
    def identity_step?(step, sections)
      step.asks_name && sections.empty?
    end

    # The picture of the character goes with its name, on the step that asks it: in its own column when the first
    # section describes its choices (described_choices), otherwise above the fields (a template with one page)
    def character_avatar_above_fields?(step, sections)
      step.asks_name && sections.any? && sheet_section_layout(sections.first.last) != :described_choices
    end

    private

    def character_step_link(character, step)
      return unless character.persisted? && character.creation_step_reached?(step)

      game_table_character_step_path(character.game_table, step.key)
    end

    def choice_effects(fields)
      fields.select { |field| field["effects"] }.to_h { |field| [field["key"], field["effects"]] }
    end

    # { "class" => ["subclass"] }: the lists whose effects add to those of the list they depend on (options_from)
    def choice_refinements(fields)
      fields.select { |field| field["options_from"] }.group_by { |field| field["options_from"] }
            .transform_values { |refining_fields| refining_fields.pluck("key") }
    end
  end
end
