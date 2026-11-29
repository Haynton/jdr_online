require "test_helper"

class LogoTest < ActionView::TestCase
  test "the mark is decorative, an open diamond and a full one in the named gold, never a raw color" do
    render partial: "shared/logo"

    assert_select "svg[aria-hidden=true].text-brass"
    assert_select "svg rect[fill=none][stroke=currentColor]", count: 1
    assert_select "svg rect[fill=currentColor]", count: 1
    assert_no_match(/#[0-9a-fA-F]{3,6}\b/, rendered)
  end

  test "the name is the same in both languages" do
    french_logo = I18n.with_locale(:fr) { render partial: "shared/logo" }
    english_logo = I18n.with_locale(:en) { render partial: "shared/logo" }

    assert_includes french_logo, "Fumble Quest"
    assert_includes english_logo, "Fumble Quest"
  end
end
