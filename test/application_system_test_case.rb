require "test_helper"
require_relative "chrome_storage_reset"

# Selenium Manager (run by selenium-webdriver to find chromedriver) sends usage statistics to
# plausible.io on every run unless this is set. It inherits the environment of the tests
ENV["SE_AVOID_STATS"] = "true"

# Between two system tests, Capybara (3.40, Chrome) clears cookies and localStorage of the server
# of the tests (Storage.clearDataForOrigin in its Chrome driver reset, see chrome_storage_reset.rb):
# a theme chosen in one test never leaks into the next one, so no setup is needed to clear it.
class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [1400, 900]

  # The system tests run in parallel, one Chrome per process: loaded, a page took up to 6 s to sign in or to connect
  # its controllers, past the 2 s Capybara waits by default, and tests failed at random (seen in the CI and on main)
  Capybara.default_max_wait_time = 5

  # A room left open keeps its live streams and their timers (the presence in the room, every 5 s) running in the
  # server of the tests, which shares its database connection with the next test: a timer caught in a transaction
  # blocked the whole suite. Closed once Capybara has left the page, so that nothing connects again
  def after_teardown
    super
    ActionCable.server.restart
  end

  private

  # A click before the Stimulus controller of an element is connected does nothing: wait for it first
  def wait_for_controller(selector, identifier)
    page.document.synchronize do
      connected = page.evaluate_script(<<~JS)
        Boolean(window.Stimulus?.getControllerForElementAndIdentifier(document.querySelector(#{selector.to_json}), #{identifier.to_json}))
      JS
      raise Capybara::ExpectationNotMet, "#{identifier} not connected on #{selector}" unless connected
    end
  end
end
