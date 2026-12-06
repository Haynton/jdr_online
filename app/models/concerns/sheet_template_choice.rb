# The template a game table plays with, chosen on the first step of its creation (and again while it is a draft):
# the table keeps a frozen copy of it (template_snapshot, read by TemplateCopy) and plays in its language (decision of
# 2 December: the game room, the creation of a character and the level up follow the language of the table)
module SheetTemplateChoice
  extend ActiveSupport::Concern

  included do
    # Asked on the first step of the creation (save(context: :details)), not for the tables made before it
    validates :sheet_template, presence: true, on: :details
    validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }, on: :details, if: :sheet_template
    after_update :forget_the_prepared_content, if: :sheet_template_replaced?
  end

  # What « Préparer ma campagne » holds for its template: the page asks before another template removes it
  def prepared_content?
    npcs.exists? || catalog_entries.exists? || disabled_catalog_keys.to_h.values.any?(&:present?)
  end

  # Changing the template while the table is a draft copies it again, with its language
  def use_sheet_template(sheet_template)
    self.sheet_template = sheet_template
    self.template_snapshot = sheet_template ? sheet_template.snapshot : {}
    self.locale = sheet_template&.locale
  end

  # What is sent live to the pages of the table is rendered in its language, whoever acted and from where (« Préparer
  # ma campagne » plays in the language of the app, the channel of the table in the default one). A table without a
  # language keeps the language in use
  def in_its_language(&)
    I18n.with_locale(locale.presence || I18n.locale, &)
  end

  private

  def sheet_template_replaced?
    saved_change_to_sheet_template_id? && sheet_template_id_before_last_save.present?
  end

  # Made with the old template (its NPC sheets, its catalog), they would not fit the new one (decision of 6 December)
  def forget_the_prepared_content
    npcs.destroy_all
    catalog_entries.destroy_all
    update_column(:disabled_catalog_keys, {})
  end
end
