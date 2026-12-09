# The title of the tab and the card shown when a link of the site is shared (Open Graph), written by layouts/_head
module PageMetaHelper
  # In public/: its version in its name, the browsers keep these files a year
  SHARE_IMAGE_PATH = "/fumble-quest-share-v1.jpg".freeze
  OPEN_GRAPH_LOCALES = { fr: "fr_FR", en: "en_US" }.freeze

  def page_title
    return t("page_meta.title") unless content_for?(:title)

    # content_for has escaped the name already: joined as a string, « L'antre » was escaped twice (« L&#39;antre »)
    safe_join([content_for(:title), t("app_name")], " · ")
  end

  def open_graph_tags
    safe_join(open_graph_properties.map { |property, content| tag.meta(property: property, content: content) }, "\n")
  end

  private

  def open_graph_properties
    {
      "og:site_name" => t("app_name"),
      "og:type" => "website",
      "og:title" => page_title,
      "og:description" => t("page_meta.description"),
      "og:url" => "#{request.base_url}#{request.path}",
      "og:locale" => OPEN_GRAPH_LOCALES.fetch(I18n.locale, "en_US")
    }.merge(share_image_properties)
  end

  def share_image_properties
    { "og:image" => "#{request.base_url}#{SHARE_IMAGE_PATH}", "og:image:width" => "1200",
      "og:image:height" => "630", "og:image:alt" => t("page_meta.image_alt") }
  end
end
