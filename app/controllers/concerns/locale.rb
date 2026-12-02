module Locale
  extend ActiveSupport::Concern

  TABLE_LANGUAGE_HEADER = "X-Table-Language".freeze

  included do
    around_action :switch_locale
    class_attribute :table_language_page, default: nil
  end

  class_methods do
    # A whole page that plays in the language of its table (decision of 2 December): the game room, the creation of a
    # character. Its id is read in table_param. What these pages ask afterwards follows by the header of
    # table_language.js
    def plays_in_table_language(only: nil, table_param: :game_table_id)
      self.table_language_page = { actions: Array(only).map(&:to_s), table_param: table_param }
    end
  end

  private

  def switch_locale(&)
    I18n.with_locale(chosen_locale, &)
  end

  # The language of the table first, where it plays in it; then the account choice, so a user keeps their language on
  # every device
  def chosen_locale(user = current_user)
    locale_from_table || locale_from_user(user) || locale_from_browser || I18n.default_locale
  end

  def locale_from_table
    table_id = table_id_for_language
    available_locale(GameTable.where(id: table_id).pick(:locale)) if table_id.present?
  end

  def table_id_for_language
    return params[:game_table_id] if asked_from_a_page_in_table_language?
    return unless table_language_page?

    params[table_language_page[:table_param]]
  end

  def table_language_page?
    return false unless table_language_page

    table_language_page[:actions].empty? || table_language_page[:actions].include?(action_name)
  end

  # A visit of a whole page leaves the room: its page plays in its own language
  def asked_from_a_page_in_table_language?
    request.headers[TABLE_LANGUAGE_HEADER].present? && !whole_page_visit?
  end

  def whole_page_visit?
    request.get? && request.format.html? && request.headers["Turbo-Frame"].blank?
  end

  def locale_from_user(user)
    available_locale(user&.locale)
  end

  def locale_from_browser
    Locales::BrowserLocaleDetector.new(request.headers["Accept-Language"]).call
  end

  def available_locale(candidate_locale)
    candidate_locale if I18n.available_locales.map(&:to_s).include?(candidate_locale.to_s)
  end
end
