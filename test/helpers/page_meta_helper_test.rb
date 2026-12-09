require "test_helper"

class PageMetaHelperTest < ActionView::TestCase
  test "a name with an apostrophe is escaped once in the title of the tab, as the page writes it" do
    content_for :title, "Scénario — L'antre du dragon"

    assert_equal "Scénario — L&#39;antre du dragon · Fumble Quest", ERB::Util.html_escape(page_title)
  end

  test "a name with markup stays text in the title" do
    content_for :title, "<b>Table</b>"

    assert_equal "&lt;b&gt;Table&lt;/b&gt; · Fumble Quest", ERB::Util.html_escape(page_title)
  end
end
