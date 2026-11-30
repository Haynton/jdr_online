require "test_helper"

# The bell alone, loaded again into its frame (NotificationsBell): its count, in the language of the page
class NotificationsBellTest < ActionDispatch::IntegrationTest
  test "the bell shows what waits for the user, in its frame" do
    user = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    requester = User.create!(email: "friend@example.com", username: "luara", password: TEST_PASSWORD)
    Friendship.create!(requester:, addressee: user)
    sign_in user

    get notifications_bell_path

    assert_response :success
    assert_select "turbo-frame#notifications-bell a[title*='1 notification']"
  end

  test "a visitor is sent to log in" do
    get notifications_bell_path

    assert_redirected_to new_user_session_path
  end
end
