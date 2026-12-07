require "test_helper"

# The routes send any other address to the site's (SiteHost): a page for good, a form sent with its method and data;
# a mistyped address or a certificate challenge never sent away
class CanonicalHostTest < ActionDispatch::IntegrationTest
  HEROKU_HOST = "fumble-quest-66f12d3412f1.herokuapp.com".freeze

  test "a page asked at another address is sent to the site's for good, path and query kept" do
    with_site_host("www.fumblequest.com") do
      host! HEROKU_HOST
      get "/game_tables?tab=archived"

      assert_response :moved_permanently
      assert_redirected_to "https://www.fumblequest.com/game_tables?tab=archived"
    end
  end

  test "a form sent to another address is sent on with its method kept" do
    with_site_host("www.fumblequest.com") do
      host! HEROKU_HOST
      post "/users/sign_in", params: { user: { email: "joueur@example.com" } }

      assert_response :permanent_redirect
      assert_redirected_to "https://www.fumblequest.com/users/sign_in"
    end
  end

  test "the site's own address is served, whatever its case" do
    with_site_host("WWW.FumbleQuest.com") do
      host! "www.fumblequest.com"
      get "/legal"

      assert_response :ok
    end
  end

  # Rails answers HEAD with the GET route: a route that names HEAD itself hid every other one from it (404)
  test "a HEAD request is served at the site's address and sent away from another" do
    with_site_host("www.fumblequest.com") do
      host! "www.fumblequest.com"
      head "/legal"
      assert_response :ok

      host! HEROKU_HOST
      head "/legal"
      assert_response :moved_permanently
    end
  end

  test "a mistyped site address sends nothing away" do
    with_site_host("https://www.fumblequest.com") do
      host! HEROKU_HOST
      get "/legal"

      assert_response :ok
    end
  end

  test "a certificate challenge is never sent away" do
    with_site_host("www.fumblequest.com") do
      host! "fumblequest.com"
      get "/.well-known/acme-challenge/token-1"

      assert_not response.redirect?
    end
  end

  test "without a site address (development, test), any address is served" do
    host! HEROKU_HOST
    get "/legal"

    assert_response :ok
  end

  private

  def with_site_host(site_host)
    original_site_host = Rails.configuration.x.site_host
    Rails.configuration.x.site_host = site_host
    yield
  ensure
    Rails.configuration.x.site_host = original_site_host
  end
end
