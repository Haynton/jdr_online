# The game master asks a roll from the game room on the die of the checks of the template (dice_rolls.checks, decision
# of 4 December). The templates of the game masters and the copies of the tables made before get, when they roll an
# initiative, checks on that same die, so that their game masters may ask a skill or a saving throw too. A part that
# already declares its checks is left as it is
class AddChecksToDiceRolls < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class TableRecord < ApplicationRecord
    self.table_name = "game_tables"
  end

  def up
    TemplateRecord.find_each do |template|
      template.update_columns(character_fields: with_checks(template.character_fields))
    end
    TableRecord.where.not(template_snapshot: nil).find_each do |game_table|
      game_table.update_columns(template_snapshot: snapshot_with(game_table.template_snapshot) { with_checks(_1) })
    end
  end

  def down
    TemplateRecord.find_each do |template|
      template.update_columns(character_fields: without_checks(template.character_fields))
    end
    TableRecord.where.not(template_snapshot: nil).find_each do |game_table|
      game_table.update_columns(template_snapshot: snapshot_with(game_table.template_snapshot) { without_checks(_1) })
    end
  end

  private

  def snapshot_with(snapshot)
    copy = snapshot.to_h
    copy.key?("character_fields") ? copy.merge("character_fields" => yield(copy["character_fields"])) : copy
  end

  def with_checks(character_fields)
    dice_rolls = character_fields.to_h["dice_rolls"]
    sides = dice_rolls.is_a?(Hash) && dice_rolls["initiative"].is_a?(Hash) && dice_rolls["initiative"]["sides"]
    return character_fields if !sides || dice_rolls.key?("checks")

    character_fields.merge("dice_rolls" => dice_rolls.merge("checks" => { "sides" => sides }))
  end

  def without_checks(character_fields)
    dice_rolls = character_fields.to_h["dice_rolls"]
    return character_fields unless dice_rolls.is_a?(Hash)

    character_fields.merge("dice_rolls" => dice_rolls.except("checks"))
  end
end
