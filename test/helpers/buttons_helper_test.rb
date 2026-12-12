require "test_helper"

class ButtonsHelperTest < ActionView::TestCase
  test "each variant brings its own colors" do
    assert_includes button_classes(:primary), "bg-primary text-primary-ink hover:bg-primary-hover"
    assert_includes button_classes(:secondary), "border border-line bg-surface text-ink"
    assert_includes button_classes(:quiet), "bg-transparent text-ink"
    assert_includes button_classes(:attention), "border border-chosen-line bg-primary-soft text-primary-soft-ink"
    assert_includes button_classes(:danger), "bg-danger text-white hover:bg-danger-hover"
  end

  test "every button shares the same shape and a visible keyboard focus" do
    %i[primary secondary quiet attention danger].each do |variant|
      assert_includes button_classes(variant).split, "rounded-lg"
      assert_includes button_classes(variant).split, "font-semibold"
      assert_includes button_classes(variant), "focus-visible:outline-focus-ring"
    end
  end

  test "the normal size is 40 px high and the default" do
    assert_includes button_classes(:primary), "h-10"
    assert_equal button_classes(:primary, size: :normal), button_classes(:primary)
  end

  test "the compact size keeps the same 40 px height, with narrower sides" do
    assert_includes button_classes(:secondary, size: :compact), "h-10 rounded-lg px-3"
  end

  test "the cross of a window follows the corner it sits in, 8 px elsewhere" do
    assert_includes button_classes(:quiet, size: :close).split, "rounded-[var(--close-radius,0.5rem)]"
    assert_not_includes button_classes(:quiet, size: :close).split, "rounded-lg"
  end

  test "the compact icon size is a 40 px square, with no side padding" do
    classes = button_classes(:quiet, size: :compact_icon).split

    assert_includes classes, "size-10"
    assert_empty classes.grep(/\Apx-/)
  end

  test "the arrow size, for the rows that scroll, is a 32 px square" do
    assert_includes button_classes(:secondary, size: :arrow).split, "size-8"
  end

  test "the close size, for the cross of a window, is a 32 px square" do
    assert_includes button_classes(:quiet, size: :close).split, "size-8"
  end

  test "a button can take the full width of its container" do
    assert_includes button_classes(:primary, full_width: true).split, "w-full"
    assert_not_includes button_classes(:primary).split, "w-full"
  end

  test "an unknown variant or size fails loudly instead of rendering an unstyled button" do
    assert_raises(KeyError) { button_classes(:primay) }
    assert_raises(KeyError) { button_classes(:primary, size: :huge) }
  end
end
