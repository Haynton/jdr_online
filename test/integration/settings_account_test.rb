require "test_helper"

class SettingsAccountTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    sign_in @user
  end

  test "the account section shows the username and email forms, log out and the danger zone" do
    get settings_account_path

    assert_response :success
    assert_select "h2", text: "Compte"
    assert_select "form[action=?] input#user_username[value=?]", settings_username_path, "player"
    assert_select "form[action=?] input[type=password]", settings_username_path, count: 0
    # Named new_email: a field named email next to a password made Safari offer the logins saved on the device
    assert_select "form[action=?] input#new-email[name='user[new_email]'][value=?]", settings_email_path,
                  "player@example.com"
    assert_select "form[action=?] input#user_current_password[type=password]", settings_email_path
    assert_select "form[action=?] button.border-line", destroy_user_session_path, text: "Se déconnecter"
    assert_select "h3", text: "Zone sensible"
  end

  test "deleting the account is a danger button that asks for a confirmation first" do
    get settings_account_path

    assert_select "form[action=?] button.bg-danger[data-turbo-confirm]", user_registration_path, text: "Supprimer"
  end

  test "account is the current section of the menu" do
    get settings_account_path

    assert_select "nav a[href=?][aria-current=page]", settings_account_path, text: "Compte"
  end

  test "the email changes with the current password" do
    patch settings_email_path, params: { user: { new_email: "new.player@example.com",
                                                 current_password: TEST_PASSWORD } }

    assert_equal "new.player@example.com", @user.reload.email
    assert_redirected_to settings_account_path
    follow_redirect!
    assert_select ".sr-only [role=status]", text: "Adresse e-mail modifiée."
  end

  test "a wrong current password keeps the email and shows the section again with the error" do
    patch settings_email_path, params: { user: { new_email: "new.player@example.com", current_password: "wrong" } }

    assert_response :unprocessable_content
    assert_equal "player@example.com", @user.reload.email
    assert_select "input#user_current_password[aria-invalid=true]"
    assert_select "nav a[href=?][aria-current=page]", settings_account_path
  end

  test "a refused email does not show an error in the username form" do
    patch settings_email_path, params: { user: { new_email: "new.player@example.com", current_password: "wrong" } }

    assert_select "form[action=?] [role=alert]", settings_email_path
    assert_select "form[action=?] [role=alert]", settings_username_path, count: 0
  end

  test "the two forms of the section have their own id" do
    get settings_account_path

    assert_select "form#username-form"
    assert_select "form#email-form"
  end

  test "the username changes without the password" do
    patch settings_username_path, params: { user: { username: "Barde" } }

    assert_equal "Barde", @user.reload.username
    assert_redirected_to settings_account_path
    follow_redirect!
    assert_select "div.fixed [data-controller=toast][role=status]", text: "Pseudo modifié."
    assert_select "#side-nav div[title=?]", "Barde", text: /Barde/
  end

  test "a refused username shows the section again, with the error only in the username form" do
    patch settings_username_path, params: { user: { username: "le barde" } }

    assert_response :unprocessable_content
    assert_equal "player", @user.reload.username
    assert_select "input#user_username[aria-invalid=true]"
    assert_select "form[action=?] [role=alert]", settings_email_path, count: 0
    assert_select "nav a[href=?][aria-current=page]", settings_account_path
  end

  test "the navigation keeps the saved username when the change is refused" do
    patch settings_username_path, params: { user: { username: "le barde" } }

    assert_select "#side-nav div[title=?]", "player", text: /player/
    assert_select "#side-nav", text: /le barde/, count: 0
  end

  test "only the username can be changed this way" do
    patch settings_username_path, params: { user: { username: "Barde", email: "new.player@example.com" } }

    assert_equal "player@example.com", @user.reload.email
  end

  test "only the email can be changed this way" do
    patch settings_email_path, params: { user: { email: "player@example.com", current_password: TEST_PASSWORD,
                                                 locale: "en", password: "another-long-password" } }

    @user.reload
    assert_equal "fr", @user.locale
    assert @user.valid_password?(TEST_PASSWORD)
  end

  test "deleting the account removes it and goes back to the home page" do
    delete user_registration_path

    assert_nil User.find_by(id: @user.id)
    assert_redirected_to root_path
  end

  test "a game master keeps their account while they run a table, told what to do" do
    table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS)
    table.participations.create!(user: @user, role: :game_master)

    delete user_registration_path

    assert User.exists?(@user.id)
    assert_redirected_to settings_account_path
    assert_equal "Vous êtes MJ de « La Crypte » : passez la main à un joueur ou supprimez la table avant de supprimer " \
                 "votre compte.", flash[:alert]
  end

  test "an invitation to a table left without a game master is no longer a notification" do
    table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS)
    game_master = User.create!(email: "gm@example.com", username: "Julien", password: TEST_PASSWORD)
    table.participations.create!(user: game_master, role: :game_master)
    table.participations.create!(user: @user, role: :player, status: :pending)
    assert_equal 1, Notification.count_for(@user)

    table.participations.game_master.destroy_all
    get notifications_path

    assert_response :success
    assert_equal 0, Notification.count_for(@user)
  end

  test "a visitor is sent to the sign in page" do
    sign_out :user
    get settings_account_path

    assert_redirected_to new_user_session_path
  end
end
