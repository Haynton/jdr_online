# The selector « Langue de la partie » of the row of the templates (game_tables/_template_language_selector): a table
# plays in the language of its template (decision of 2 December), so the row shows the templates of one language at a
# time, never two « Fantasy héroïque » side by side (the card of a template shows its name and its description only)
module TemplateLanguagesHelper
  # The selector, one pill holding the two languages: the shape of the filter pills next to it (32 px, line border,
  # 13 px), in one piece so as not to read as two more filters (decision of Anthony, 2 December: the field-like
  # segmented control of the theme selector did not fit our art direction on this page)
  TEMPLATE_LANGUAGE_SELECTOR_CLASSES = %w[
    inline-flex h-8 w-fit items-center gap-0.5 rounded-full border border-line p-0.5
  ].join(" ").freeze
  # One language of the selector: a radio button hidden from sight but still focused and read, its label the chosen
  # one in the gold tone of the pills and of the active link (primary-soft, 6.05 and 8.24), bold too, not by color alone
  TEMPLATE_LANGUAGE_CHOICE_CLASSES = %w[
    inline-flex h-full cursor-pointer items-center rounded-full px-3 text-[13px] font-medium text-ink transition-colors
    not-has-checked:hover:bg-surface-raised
    has-checked:bg-primary-soft has-checked:font-semibold has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  TEMPLATE_CARD_CLASSES = "relative w-[62%] shrink-0 sm:w-56".freeze

  # The language the row opens on: the one of the table (its template, kept when the form comes back with an error),
  # else the one the selector showed when the form was sent, else the language of the page
  def template_language(game_table)
    game_table.locale.presence || params[:template_language].presence_in(app_locales) || I18n.locale.to_s
  end

  # Each language named in its own language (locale_names), so that a player always finds theirs
  def template_language_choices(chosen_language)
    app_locales.map do |locale|
      { value: locale, name: t("locale_names.#{locale}"), chosen: locale == chosen_language }
    end
  end

  def template_language_selector_classes
    TEMPLATE_LANGUAGE_SELECTOR_CLASSES
  end

  def template_language_choice_classes
    TEMPLATE_LANGUAGE_CHOICE_CLASSES
  end

  # A template of another language is hidden from the start: without JavaScript, the row shows the templates of one
  # language, and nothing jumps when the page loads
  def sheet_template_card_classes(sheet_template, chosen_language)
    return TEMPLATE_CARD_CLASSES if sheet_template.locale == chosen_language

    "#{TEMPLATE_CARD_CLASSES} hidden"
  end

  # Read by template_language_controller.js, and on the first step of the creation by the pills of the origins
  def sheet_template_card_data(sheet_template, filterable:)
    language_data = { template_language_target: "card", locale: sheet_template.locale }
    filterable ? language_data.merge(sheet_template_card_filter_data(sheet_template)) : language_data
  end

  private

  def app_locales
    I18n.available_locales.map(&:to_s)
  end
end
