# The cover of their own a game master gives a table (CustomCover), at the start of the row of the covers: the tile
# that imports one, then its choice « Votre image » (once a picture is saved or framed),
# game_tables/_custom_cover_choices.
# Two looks, those of the row it starts, each tile of the size of the covers around it: the thumbnails of the first
# step of the creation, the cards of the section General of the settings. The tile that imports is the frame of every
# picture to send (shared/_image_upload, compact), « Importer » in its middle (Anthony's request)
module CustomCoversHelper
  CUSTOM_COVER_LOOKS = {
    thumbnail: {
      import: "aspect-video w-24 rounded-md sm:w-32",
      choice: "", picture: "aspect-video w-24 sm:w-32", line: "sr-only", remove: "top-1 left-1 size-5"
    },
    card: {
      import: "w-[62%] rounded-xl sm:w-44",
      choice: "w-[62%] sm:w-44", picture: "aspect-video w-full", line: "block px-3 py-2 text-sm text-ink",
      remove: "top-2 left-2 size-6"
    }
  }.freeze

  # « Retirer l'image », a small round button over the top left corner of the picture (the check of a card chosen is
  # on the right). Shown only with JavaScript (scripted:), which does what it says
  REMOVE_BUTTON_CLASSES = %w[
    absolute hidden items-center justify-center rounded-full bg-page/85 text-ink ring-1 ring-line
    hover:bg-surface-raised scripted:flex
  ].join(" ").freeze

  CHOICE_LABEL_CLASSES = { thumbnail: :cover_thumbnail_classes, card: :choice_tile_classes }.freeze

  # The cover of a table, for image_tag: its own picture (CustomCover), or a cover of the app; the default cover for
  # any other key (« custom » whose picture was taken away): never a cover without a picture. A path, not a whole
  # address: the cards of « Mes tables » are also drawn for a broadcast, outside any request (TableBroadcasts)
  def table_cover(game_table)
    return custom_cover_path(game_table) if custom_cover_shown?(game_table)

    known = GameTable::COVER_IMAGES.include?(game_table.cover_image)
    GameTable.cover_image_path(known ? game_table.cover_image : GameTable::DEFAULT_COVER_IMAGE)
  end

  # Chosen and saved: a picture refused (or not saved yet) has no address
  def custom_cover_shown?(game_table)
    game_table.custom_cover_chosen? && saved_custom_cover?(game_table)
  end

  def saved_custom_cover?(game_table)
    game_table.custom_cover.attached? && game_table.custom_cover.blob.persisted?
  end

  # On every picture of a cover: the default cover in its place if it cannot be shown (a file lost by the storage),
  # cover_fallback_controller.js
  def cover_fallback_data
    { controller: "cover-fallback", cover_fallback_url_value: image_path(default_cover_image_path),
      action: "error->cover-fallback#failed" }
  end

  def custom_cover_classes(look, part)
    CUSTOM_COVER_LOOKS.fetch(look).fetch(part)
  end

  def custom_cover_choice_classes(look)
    send(CHOICE_LABEL_CLASSES.fetch(look))
  end

  def custom_cover_remove_classes(look)
    "#{REMOVE_BUTTON_CLASSES} #{custom_cover_classes(look, :remove)}"
  end

  # Served by the site itself (proxy of Active Storage): one fixed address, kept by the browser for good, with no
  # redirection to a signed address that expires. Through the redirection, the cover of the chosen table of
  # « Mes tables » stayed broken in Anthony's browser (a « ? »), the card showing the same picture (decision of
  # 30 November)
  def custom_cover_path(game_table)
    rails_storage_proxy_path(game_table.custom_cover, only_path: true)
  end

  # The address of the picture saved, nil before one is (or while the one sent is refused)
  def saved_custom_cover_path(game_table)
    custom_cover_path(game_table) if saved_custom_cover?(game_table)
  end

  # What avatar_cropper_controller.js frames and sends: 1600 x 640 px, the shape of the covers of the app
  def custom_cover_cropper_data
    { controller: "custom-cover avatar-cropper", action: "avatar-cropper:kept->custom-cover#show",
      custom_cover_default_cover_value: GameTable::DEFAULT_COVER_IMAGE,
      avatar_cropper_keep_value: true, avatar_cropper_file_name_value: "cover",
      avatar_cropper_output_size_value: CustomCover::CUSTOM_COVER_OUTPUT_WIDTH,
      avatar_cropper_output_height_value: CustomCover::CUSTOM_COVER_OUTPUT_HEIGHT }
  end

  # On the first step of the creation, the radio button changes the picture behind the name
  # (cover_preview_controller.js)
  def custom_cover_radio_data(game_table, look)
    data = { custom_cover_target: "radio", cover_url: saved_custom_cover_path(game_table) }
    look == :thumbnail ? data.merge(action: "cover-preview#show") : data
  end

  # The window that frames it, its own title and help (not the face of an avatar)
  def custom_cover_crop_picker
    { id: "custom-cover", shape: :cover, crop_title: t("game_tables.custom_cover_choices.crop_title"),
      crop_hint: t("game_tables.custom_cover_choices.crop_hint") }
  end

  def custom_cover_hint
    t("game_tables.custom_cover_choices.hint", count: CustomCover::CUSTOM_COVER_MAX_SIZE / 1.megabyte)
  end
end
