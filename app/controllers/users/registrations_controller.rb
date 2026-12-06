module Users
  class RegistrationsController < Devise::RegistrationsController
    include DeviseLocale
    include ScreenReaderNotice

    before_action :permit_username, only: :create

    # The old account page (/users/edit) and its form are replaced by the settings:
    # the language in Display, the email and the account deletion in Account, the password in Security
    def edit
      redirect_to settings_account_path
    end

    # Nothing is changed here: an old form or bookmark lands on the account settings
    def update
      redirect_to settings_account_path
    end

    # A game master keeps their account while they run a table: deleted, they left it without one, their players
    # stuck in it and their invitations broken
    def destroy
      tables = resource.game_tables.merge(Participation.game_master).pluck(:name)
      return super if tables.empty?

      redirect_to settings_account_path, alert: t(".game_master_of_tables", count: tables.size,
                                                                            tables: tables.to_sentence)
    end

    protected

    # Devise only accepts the email and the password at sign up
    def permit_username
      devise_parameter_sanitizer.permit(:sign_up, keys: [:username])
    end

    # Only the browser language is stored: a user without one keeps following the default locale
    def build_resource(hash = {})
      super
      resource.locale ||= locale_from_browser
    end
  end
end
