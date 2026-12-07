require "test_helper"

class SignInLocaleTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
  end

  test "the sign in message uses the user's language, not the browser's" do
    post user_session_path,
         params: { user: { email: @user.email, password: TEST_PASSWORD } },
         headers: english_browser
    follow_redirect!(headers: english_browser)

    assert_select "[role=status]", text: I18n.t("devise.sessions.signed_in", locale: :fr)
  end

  test "the sign in message is for screen readers only: the page already shows the user is signed in" do
    post user_session_path, params: { user: { email: @user.email, password: TEST_PASSWORD } }
    follow_redirect!

    assert_select ".sr-only [role=status]", text: I18n.t("devise.sessions.signed_in", locale: :fr)
    assert_select "[role=status]", count: 1
  end

  test "the sign out message is for screen readers only too: the home page already shows the user is signed out" do
    sign_in @user
    delete destroy_user_session_path
    follow_redirect!

    signed_out = I18n.t("devise.sessions.signed_out", locale: :en)
    assert_select ".sr-only [role=status]", text: signed_out, count: 1
    # The home page has statuses of its own (the board, the map editor): only the message is counted
    assert_select "[role=status]", text: signed_out, count: 1
  end

  test "the sign out message follows the browser, like the page that shows it" do
    sign_in @user

    delete destroy_user_session_path, headers: english_browser
    follow_redirect!(headers: english_browser)

    assert_select "html[lang=?]", "en"
    assert_select "[role=status]", text: I18n.t("devise.sessions.signed_out", locale: :en)
  end

  private

  # A new hash each time: follow_redirect! adds its own headers to the hash it receives
  def english_browser
    { "Accept-Language" => "en" }
  end
end
