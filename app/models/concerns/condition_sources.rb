# A character deleted (a defeated goblin removed) is forgotten as the source of the conditions it gave: otherwise the
# validation of FighterConditions refused every later save of the characters it frightened or grappled
module ConditionSources
  extend ActiveSupport::Concern

  included do
    after_destroy :forget_as_a_condition_source
  end

  private

  def forget_as_a_condition_source
    return if destroyed_by_association || game_table.nil?

    game_table.characters.where("condition_details::text LIKE '%source_id%'").find_each do |character|
      kept = details_without_source(character.condition_details)
      character.update_columns(condition_details: kept) unless kept == character.condition_details
    end
  end

  def details_without_source(condition_details)
    kept = condition_details.to_h do |key, details|
      [key, details["source_id"] == id ? details.except("source_id") : details]
    end
    kept.reject { |_key, details| details.empty? }
  end
end
