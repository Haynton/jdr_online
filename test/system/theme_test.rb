require "application_system_test_case"

class ThemeTest < ApplicationSystemTestCase
  test "a visitor chooses the dark theme on the sign in page and keeps it after a reload" do
    visit new_user_session_path
    wait_for_controller("[data-controller=theme]", "theme")
    find("[data-theme-choice-param='dark']").click

    # Waits for the class, unlike a script read once (it failed at random when the page was slow)
    assert_selector "html.dark", visible: :all
    assert_selector "[data-theme-choice-param='dark'][aria-pressed='true']"

    refresh

    assert dark_theme_applied?
  end

  # Day and night only on the visitor pages: the choice pressed is the theme the device shows
  test "a new visitor follows the theme of their device" do
    visit new_user_session_path
    device_theme = page.evaluate_script("matchMedia('(prefers-color-scheme: dark)').matches") ? "dark" : "light"

    assert_selector "[data-theme-choice-param='#{device_theme}'][aria-pressed='true']"
    assert_no_selector "[data-theme-choice-param='system']"
  end

  private

  def dark_theme_applied?
    page.evaluate_script("document.documentElement.classList.contains('dark')")
  end
end
