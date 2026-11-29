# The first step of the creation of a table, drawn as the table on its cover (game_tables/_details_form, decision of
# 29 November): the name and the description typed on it, the covers in thumbnails at its foot, the titles in gold
# small capitals
module TableCreationCoverHelper
  # A cover of the first step of the creation, a thumbnail at the foot of the picture: its radio button hidden
  # (sr-only, peer), a gold outline once chosen, the outline of the focus from the keyboard
  COVER_THUMBNAIL_CLASSES = %w[
    block cursor-pointer overflow-hidden rounded-lg ring-1 ring-line transition-shadow hover:ring-field-line
    peer-checked:ring-2 peer-checked:ring-brass peer-checked:ring-offset-2 peer-checked:ring-offset-page
    peer-focus-visible:outline-2 peer-focus-visible:outline-offset-4 peer-focus-visible:outline-focus-ring
  ].join(" ").freeze

  # The name and the description typed straight on the cover (decision of 29 November): no frame, no underline, a
  # light background on hover and while typing shows the room of the field; red once refused
  TYPED_ON_COVER_CLASSES = %w[
    -mx-2 min-w-0 rounded-lg bg-transparent px-2 text-ink placeholder:text-ink/55 transition-colors
    hover:bg-page/40 focus:bg-page/50 focus:outline-none aria-invalid:ring-1 aria-invalid:ring-error-ink
  ].join(" ").freeze

  # The titles of the first step: gold small capitals, the cover and the template the same (decision of 29 November)
  CREATION_TITLE_CLASSES = "text-xs font-semibold tracking-wider text-brass uppercase".freeze

  def cover_thumbnail_classes
    COVER_THUMBNAIL_CLASSES
  end

  def typed_on_cover_classes(size_classes)
    "#{TYPED_ON_COVER_CLASSES} #{size_classes}"
  end

  def creation_title_classes
    CREATION_TITLE_CLASSES
  end

  # The picture behind the name: the default cover while the one sent is refused (it is not a picture of the app)
  def creation_cover_path(game_table)
    known = GameTable::COVER_IMAGES.include?(game_table.cover_image)
    GameTable.cover_image_path(known ? game_table.cover_image : GameTable::DEFAULT_COVER_IMAGE)
  end

  # A cover sent with its radio button: cover_preview_controller.js shows it behind the name at once
  def cover_thumbnail_radio_options(cover_image)
    cover_url = image_path(GameTable.cover_image_path(cover_image))
    { class: "peer sr-only", data: { action: "cover-preview#show", cover_url: cover_url } }
  end
end
