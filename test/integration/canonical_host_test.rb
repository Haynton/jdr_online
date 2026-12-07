require "test_helper"

# The site answers at one address only (APP_HOST): the Heroku address sends there, path and query kept
class CanonicalHostTest < ActionDispatch::IntegrationTest
  test "in production, another address is sent to APP_HOST for good, path and query kept" do
    in_production_at("www.fumblequest.com") do
      host! "fumble-quest-66f12d3412f1.herokuapp.com"
      get "/game_tables?tab=archived"

      assert_response :moved_permanently
      assert_redirected_to "https://www.fumblequest.com/game_tables?tab=archived"
    end
  end

  test "in production, APP_HOST itself is served" do
    in_production_at("www.fumblequest.com") do
      host! "www.fumblequest.com"
      get "/legal"

      assert_response :ok
    end
  end

  test "out of production, any address is served" do
    host! "fumble-quest-66f12d3412f1.herokuapp.com"
    get "/legal"

    assert_response :ok
  end

  private

  # Rails.env and APP_HOST always put back in ensure, even if an assertion fails
  def in_production_at(app_host)
    original_environment = Rails.env
    original_app_host = ENV.fetch("APP_HOST", nil)
    Rails.env = "production"
    ENV["APP_HOST"] = app_host
    yield
  ensure
    Rails.env = original_environment
    ENV["APP_HOST"] = original_app_host
  end
end
