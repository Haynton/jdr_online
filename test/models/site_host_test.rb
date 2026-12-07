require "test_helper"

class SiteHostTest < ActiveSupport::TestCase
  HEROKU_HOST = "fumble-quest-66f12d3412f1.herokuapp.com".freeze

  test "a bare host name is the site's, in lower case" do
    assert_equal "www.fumblequest.com", SiteHost.new("  WWW.FumbleQuest.com ").name
    assert_not SiteHost.new("www.fumblequest.com").mistyped?
  end

  test "a mistyped address is no site's address, and says so" do
    ["https://www.fumblequest.com", "www.fumblequest.com/", "www.fumblequest.com:443", "www fumblequest.com",
     "localhost", "-www.fumblequest.com", "www..fumblequest.com"].each do |mistyped|
      site_host = SiteHost.new(mistyped)

      assert_nil site_host.name, "#{mistyped.inspect} taken as a host name"
      assert site_host.mistyped?, "#{mistyped.inspect} not told as mistyped"
    end
  end

  test "no address at all is not a mistake: nothing is sent away" do
    [nil, "", "  "].each do |blank|
      site_host = SiteHost.new(blank)

      assert_not site_host.mistyped?
      assert_not site_host.sends_away?(request_to(HEROKU_HOST, "/"))
    end
  end

  test "another address is sent away, never the site's own, whatever its case" do
    site_host = SiteHost.new("www.fumblequest.com")

    assert site_host.sends_away?(request_to(HEROKU_HOST, "/game_tables"))
    assert site_host.sends_away?(request_to("fumblequest.com", "/"))
    assert_not site_host.sends_away?(request_to("WWW.FUMBLEQUEST.COM", "/game_tables"))
  end

  test "a mistyped address sends nothing away" do
    assert_not SiteHost.new("https://www.fumblequest.com").sends_away?(request_to(HEROKU_HOST, "/"))
  end

  test "a certificate challenge is answered on the address asked" do
    site_host = SiteHost.new("www.fumblequest.com")

    assert_not site_host.sends_away?(request_to("fumblequest.com", "/.well-known/acme-challenge/token-1"))
  end

  test "the address sent to keeps the path and the query" do
    url = SiteHost.new("www.fumblequest.com").url_for(request_to(HEROKU_HOST, "/game_tables?tab=archived"))

    assert_equal "https://www.fumblequest.com/game_tables?tab=archived", url
  end

  private

  def request_to(host, path)
    ActionDispatch::Request.new(Rack::MockRequest.env_for("http://#{host}#{path}"))
  end
end
