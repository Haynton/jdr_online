# A template of a game master had no language; it now keeps the language of the template it was copied from (decision
# of 2 December: a game table plays in the language of its template). The templates already duplicated take the
# language of their nearest ancestor that has one, else the language of their owner, else the default language
class GiveALanguageToDuplicatedSheetTemplates < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class UserRecord < ApplicationRecord
    self.table_name = "users"
  end

  def up
    TemplateRecord.where(locale: nil).find_each do |template|
      template.update_columns(locale: inherited_locale(template))
    end
    change_column_null :sheet_templates, :locale, false
  end

  def down
    change_column_null :sheet_templates, :locale, true
    TemplateRecord.where.not(owner_id: nil).update_all(locale: nil)
  end

  private

  def inherited_locale(template)
    ancestor_locale(template) || owner_locale(template) || I18n.default_locale.to_s
  end

  # The parent of a copy may itself be a copy: go up until a template has a language (a deleted parent ends the walk)
  def ancestor_locale(template)
    ancestor = TemplateRecord.find_by(id: template.parent_id)
    ancestor = TemplateRecord.find_by(id: ancestor.parent_id) while ancestor && ancestor.locale.nil?
    ancestor&.locale
  end

  def owner_locale(template)
    UserRecord.find_by(id: template.owner_id)&.locale
  end
end
