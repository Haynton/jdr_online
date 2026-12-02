# A game table plays in the language of its template (decision of 2 December), copied with it at the creation
# (GameTable#use_sheet_template) and never changed. The tables made before take the language of their template, else
# the language of their game master, else the default language
class AddLocaleToGameTables < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TableRecord < ApplicationRecord
    self.table_name = "game_tables"
  end

  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class ParticipationRecord < ApplicationRecord
    self.table_name = "participations"
  end

  class UserRecord < ApplicationRecord
    self.table_name = "users"
  end

  def up
    add_column :game_tables, :locale, :string
    TableRecord.reset_column_information
    TableRecord.find_each { |game_table| game_table.update_columns(locale: inherited_locale(game_table)) }
  end

  def down
    remove_column :game_tables, :locale
  end

  private

  def inherited_locale(game_table)
    template_locale(game_table) || game_master_locale(game_table) || I18n.default_locale.to_s
  end

  def template_locale(game_table)
    TemplateRecord.find_by(id: game_table.sheet_template_id)&.locale
  end

  def game_master_locale(game_table)
    game_master = ParticipationRecord.find_by(game_table_id: game_table.id, role: "game_master")
    UserRecord.find_by(id: game_master&.user_id)&.locale
  end
end
