require "test_helper"

class SpecTagsHelperTest < ActionView::TestCase
  teardown do
    Rails.env = "test"
  end

  test "a piece is tagged with its mockup name in development and test" do
    assert_equal({ spec: "turn-card.name" }, spec_tag("turn-card.name"))
  end

  test "nothing is written without a name" do
    assert_empty spec_tag(nil)
  end

  # Minitest 6 has no stub: the environment is switched for real, put back in teardown
  test "production pages carry no tag" do
    Rails.env = "production"

    assert_empty spec_tag("turn-card.name")
  end
end
