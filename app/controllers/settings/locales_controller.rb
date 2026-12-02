module Settings
  # Saves the interface language without the current password: unlike the email or the password,
  # it protects nothing. The display section sends it as soon as the list changes (not the game room, which plays in
  # the language of its table)
  class LocalesController < ApplicationController
    def update
      return redirect_to(settings_display_path, alert: t(".unavailable")) unless current_user.update(locale_params)

      # The page that follows, and this message, are already in the new language. The page itself shows the change:
      # the message is for screen readers only
      I18n.locale = chosen_locale
      redirect_to settings_display_path, flash: { screen_reader_notice: t(".updated") }
    end

    private

    def locale_params
      params.expect(user: [:locale])
    end
  end
end
