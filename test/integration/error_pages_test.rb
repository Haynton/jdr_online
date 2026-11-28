require "test_helper"

# The error pages: a d20 that always rolls a 1, then what went wrong, in the language of the reader; shown for the
# errors of the app as soon as the details of an error are not shown (production)
class ErrorPagesTest < ActionDispatch::IntegrationTest
  test "each error page says its code and rolls a fumble on a d20" do
    { 400 => "Cette demande est illisible", 404 => "Cette page est introuvable",
      422 => "Cette action n'a pas pu aboutir", 500 => "Le serveur a trébuché" }.each do |status, title|
      get "/#{status}", headers: { "Accept-Language" => "fr" }

      assert_response status
      assert_select "h1", title
      assert_select "p", "Erreur #{status}"
      assert_select "[data-controller=dice-roll-animation][data-dice-roll-animation-stays-value=true]" \
                    ":not([data-dice-roll-animation-sound-url-value])"
      assert_select "[data-dice-roll-animation-target=face][data-final='1']", count: 1
      assert_select "p", "Échec critique"
    end
  end

  test "in English, the fumble says its name" do
    get "/404", headers: { "Accept-Language" => "en" }

    assert_select "h1", "This page cannot be found"
    assert_select "p", "Fumble!"
    assert_select "a[href='/']", "Back to home"
  end

  test "an error of the app shows the page, whatever the request asked for" do
    sign_in User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")

    without_detailed_exceptions do
      get "/game_tables/0", headers: { "Accept-Language" => "fr" }
      assert_response :not_found
      assert_select "h1", "Cette page est introuvable"

      post "/404", as: :json
      assert_response :not_found
      assert_equal "text/html", response.media_type
    end
  end

  private

  # Rails shows the details of an error in development and in the tests; production shows the error page
  def without_detailed_exceptions
    env_config = Rails.application.env_config
    detailed = env_config["action_dispatch.show_detailed_exceptions"]
    env_config["action_dispatch.show_detailed_exceptions"] = false
    yield
  ensure
    env_config["action_dispatch.show_detailed_exceptions"] = detailed
  end
end
