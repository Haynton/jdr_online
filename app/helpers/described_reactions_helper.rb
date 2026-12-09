# « Autre réaction » of the window « Réaction »: a reaction a player describes in their own words while another
# fighter plays, when the template lets them (improvised_reaction; GeneralActions::React). Its field and the submit
# button it takes once chosen are worked by described_reaction_controller.js
module DescribedReactionsHelper
  # One line of 32 px, as the mockup draws it (turn-bottom.html, .free-text)
  FIELD_CLASSES = ((SimpleFormFieldClasses::INPUT.split - TextInput::FIXED_HEIGHT_CLASSES - %w[px-3 text-sm]) +
                   %w[h-8 px-2.5 text-xs]).join(" ").freeze

  # Never on its own turn, where GeneralActions::React refuses it (a fall offers « Feuille morte » alone)
  def described_reaction_offered?(token)
    token.character.game_table.improvised_reaction.present? && !token.its_turn?
  end

  def described_reaction_spent?(token)
    token.turn_action_spent?(token.character.game_table.improvised_reaction["turn_action"])
  end

  # On the right of « Autre réaction »: « à décrire », or « Réaction utilisée »
  def described_reaction_side_text(token, spent:)
    game_table = token.character.game_table
    return turn_window_spent_text(game_table, game_table.improvised_reaction["turn_action"]) if spent

    t("game_tables.board_tokens.reactions.described.side")
  end

  def described_reaction_form_data(token)
    return {} unless described_reaction_offered?(token)

    { controller: "described-reaction", action: "change->described-reaction#choose",
      described_reaction_url_value: game_table_board_token_described_reaction_path(token.character.game_table, token),
      described_reaction_describe_value: t("game_tables.board_tokens.reactions.described.describe",
                                           name: token.displayed_name) }
  end
end
