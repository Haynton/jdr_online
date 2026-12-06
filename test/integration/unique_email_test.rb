require "test_helper"

# One account per email address, whatever its case, its spaces, its invisible characters or its full-width letters:
# at sign up and when the address is changed in the settings
class UniqueEmailTest < ActionDispatch::IntegrationTest
  setup do
    @anna = User.create!(email: "anna@example.com", username: "anna", password: TEST_PASSWORD)
  end

  test "signing up again with the same address is refused, however it is written" do
    ["anna@example.com", "Anna@Example.COM", " anna@example.com ", "anna@example.com​", "ａnna@example.com"]
      .each_with_index do |email, index|
        sign_up = { username: "anna#{index}", email: email, password: TEST_PASSWORD,
                    password_confirmation: TEST_PASSWORD }
        assert_no_difference -> { User.count }, "#{email.inspect} made a second account" do
          post user_registration_path, params: { user: sign_up }
        end
        assert_response :unprocessable_content
      end
  end

  test "an address written with full-width letters is stored as typed on a keyboard, and signs in" do
    user = User.create!(email: "ＢＯＢ@example.com​", username: "bob", password: TEST_PASSWORD)

    assert_equal "bob@example.com", user.email
    post user_session_path, params: { user: { email: "Bob@example.com", password: TEST_PASSWORD } }

    assert_redirected_to game_tables_path
  end

  test "changing one's address to the address of another account is refused" do
    User.create!(email: "bob@example.com", username: "bob", password: TEST_PASSWORD)
    sign_in @anna

    patch settings_email_path, params: { user: { new_email: "BOB@example.com", current_password: TEST_PASSWORD } }

    assert_response :unprocessable_content
    assert_equal "anna@example.com", @anna.reload.email
  end
end
