module PageBackgroundsHelper
  # The pages under a large cover ("My tables") ask for the deeper night of the dark theme (page-deep):
  # the plain gray of the other pages (page) washed out their landscape
  def use_deep_page_background
    content_for :page_background, "bg-page-deep"
  end

  # The page color under a worn parchment, very faint (the home page, a trial of 7 December)
  def use_parchment_page_background
    content_for :page_background, "bg-page parchment"
  end

  def page_background_class
    content_for(:page_background).presence || "bg-page"
  end
end
