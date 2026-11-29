module Settings
  # Changes the email address, confirmed by the current password (Devise's update_with_password).
  # On an error, the account section shows again with its fields in red
  class EmailsController < BaseController
    def update
      # A copy from the database, not current_user: with a wrong password, Devise still puts the refused
      # email on the object, and the rest of the page would see it as the saved one
      @user_for_email = User.find(current_user.id)
      # The field already shows the new email: the message is for screen readers only
      if @user_for_email.update_with_password(email_params)
        return redirect_to(settings_account_path, flash: { screen_reader_notice: t(".updated") })
      end

      @user_for_email.clean_up_passwords
      @user_for_username = current_user
      render "settings/accounts/show", status: :unprocessable_content
    end

    private

    # The field of the new address is named new_email (Safari offered its saved logins in a field named email next to
    # a password); email is still read for a form sent without it
    def email_params
      changes = params.expect(user: %i[new_email email current_password])
      { email: changes[:new_email].presence || changes[:email], current_password: changes[:current_password] }
    end
  end
end
