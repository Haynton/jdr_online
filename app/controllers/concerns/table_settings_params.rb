# The rules of a table a game master may change: the starting level and the ways to play the rules of its template,
# the rules of the game room. Shared by the step Settings of the creation (GameTables::SettingsController) and the
# window of the settings of the table (GameTables::TableSettingsController), so that both accept the same fields.
# Nothing sent by a template without settings: the table keeps what it has
module TableSettingsParams
  extend ActiveSupport::Concern

  RULE_ATTRIBUTES = %i[
    starting_level players_choose_level ability_method_choice hit_point_method_choice starting_equipment_method_choice
    higher_level_equipment_method_choice progression_method_choice limit_skill_choices origin_feats level_feats
    ability_scores_typed ability_rerolls multiclassing encumbrance encounter_from_board manual_dice_rolls
  ].freeze

  private

  def table_rules_params
    params.fetch(:game_table, {}).permit(*RULE_ATTRIBUTES)
  end
end
