require "test_helper"

class SegmentedButtonsHelperTest < ActionView::TestCase
  test "the rail is the one of the theme selector, a group named by its label" do
    html = view.segmented_buttons(label: "Agir", spec: "turn-card.verb-rail") { "" }

    assert_includes html, SegmentedButtonsHelper::RAIL_CLASSES
    assert_includes html, 'role="group"'
    assert_includes html, 'aria-label="Agir"'
    assert_includes html, 'data-spec="turn-card.verb-rail"'
  end

  test "the pressed button is written by the server, so a morphing keeps it" do
    pressed = view.segmented_button(label: "Sorts", pressed: true)
    not_pressed = view.segmented_button(label: "Objets")

    assert_includes pressed, 'aria-pressed="true"'
    assert_includes not_pressed, 'aria-pressed="false"'
  end

  test "a button keeps its own data and options beside its spec tag" do
    html = view.segmented_button(label: "Attaquer", spec: "turn-card.verb-spent", disabled: true,
                                 data: { action: "turn-card#open" })

    assert_includes html, 'type="button"'
    assert_includes html, 'disabled="disabled"'
    assert_includes html, 'data-action="turn-card#open"'
    assert_includes html, 'data-spec="turn-card.verb-spent"'
  end

  test "on a phone the icon stands alone, its name kept for screen readers and in the tooltip" do
    html = view.segmented_button(label: "Sorts", icon: "grimoire", icon_only_on_phone: true)

    assert_includes html, SegmentedButtonsHelper::ICON_ONLY_ON_PHONE_CLASSES
    assert_includes html, 'title="Sorts"'
    assert_includes html, "max-md:sr-only"
  end

  test "the theme selector sits on the same rail" do
    html = view.render("shared/theme_selector")

    assert_includes html, SegmentedButtonsHelper::RAIL_CLASSES
  end
end
