# The template a game table plays with, chosen on the first step of its creation (and again while it is a draft):
# the table keeps a frozen copy of it (template_snapshot, read by TemplateCopy) and plays in its language (decision of
# 2 December: the game room, the creation of a character and the level up follow the language of the table)
module SheetTemplateChoice
  extend ActiveSupport::Concern

  included do
    # Asked on the first step of the creation (save(context: :details)), not for the tables made before it
    validates :sheet_template, presence: true, on: :details
    validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }, on: :details, if: :sheet_template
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
end
