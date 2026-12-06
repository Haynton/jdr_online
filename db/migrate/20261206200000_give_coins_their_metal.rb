# The coins of the purse get the metal they are struck in (Anthony's request of 6 December: the coins of the purse « ont
# toutes la même couleur »), in the templates and the copies of the tables made before: a coin of the SRD (a field
# marked currency: true whose key is one of the five metals) gets coin_metal. A coin that declares one is left as it is
class GiveCoinsTheirMetal < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class TableRecord < ApplicationRecord
    self.table_name = "game_tables"
  end

  METALS = %w[copper silver electrum gold platinum].freeze

  def up
    change_everywhere(adding: true)
  end

  def down
    change_everywhere(adding: false)
  end

  private

  def change_everywhere(adding:)
    TemplateRecord.find_each do |template|
      template.update_columns(character_fields: character_fields_for(template.character_fields, adding:))
    end
    TableRecord.where.not(template_snapshot: nil).find_each do |game_table|
      snapshot = game_table.template_snapshot.to_h
      snapshot["character_fields"] &&= character_fields_for(snapshot["character_fields"], adding:)
      game_table.update_columns(template_snapshot: snapshot)
    end
  end

  def character_fields_for(character_fields, adding:)
    fields = character_fields.is_a?(Hash) && character_fields["fields"]
    return character_fields unless fields.is_a?(Array) && fields.all?(Hash)

    character_fields.merge("fields" => fields.map { |field| field_for(field, adding:) })
  end

  def field_for(field, adding:)
    return field unless field["currency"] == true && METALS.include?(field["key"])
    return field.except("coin_metal") unless adding

    field.key?("coin_metal") ? field : field.merge("coin_metal" => field["key"])
  end
end
