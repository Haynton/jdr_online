# One way to send a picture on the whole site (decision of 1 December, Anthony): shared/_image_upload. Empty, the drop
# zone of the map editor, a dashed frame that says « Déposez une image ici » and that is the label of its file field;
# filled, the portrait of the step « Votre héros », the picture over the whole frame and a dark band at its foot that
# holds « Changer » and « Retirer ». A picture dropped on it is taken like a picture chosen (image_drop_controller.js).
# Used by the pickers of an avatar (AvatarsHelper), the cover of a table (CustomCoversHelper) and the maps on a
# picture (map_templates/_picture_tools, game_rooms/_map_editor_picture, game_tables/game_maps/_form)
module ImageUploadsHelper
  # A border, not an outline: inside the frame, whose size the page gives. Gold while a file is dragged over it
  # (data-dragging on the frame, group upload). On surface-raised and primary-soft, the text turns ink (muted would
  # fall under 4.5 there)
  EMPTY_FRAME_CLASSES = %w[
    relative flex size-full cursor-pointer flex-col items-center justify-center gap-1.5 rounded-[inherit] border-2
    border-dashed border-field-line bg-surface px-3 text-center text-muted transition-colors hover:border-chosen-line
    hover:bg-surface-raised hover:text-ink group-data-dragging/upload:border-chosen-line
    group-data-dragging/upload:bg-primary-soft group-data-dragging/upload:text-ink has-[:focus-visible]:outline-2
    has-[:focus-visible]:outline-offset-2 has-[:focus-visible]:outline-focus-ring
  ].join(" ").freeze

  # A frame without a shape of its own (a map, whatever its proportions): as high as its lines
  FREE_FRAME_CLASSES = "w-full rounded-xl *:py-5".freeze

  # The band over the foot of a picture: always dark, whatever the theme, for it lies on a photo of any colour.
  # A small frame keeps the icons of its buttons only, their names read by screen readers and shown in a tooltip
  BAND_CLASSES = {
    large: "absolute inset-x-0 bottom-0 flex h-12 items-center justify-between bg-black/60 px-3",
    compact: "absolute inset-x-0 bottom-0 flex h-10 items-center justify-center gap-3 bg-black/60"
  }.freeze
  BAND_BUTTON_CLASSES = %w[
    flex cursor-pointer items-center gap-1.5 rounded-md px-1 py-1 text-sm font-semibold text-[#fbf5e8] hover:underline
    focus-visible:outline-2 focus-visible:outline-focus-ring has-[:focus-visible]:outline-2
    has-[:focus-visible]:outline-focus-ring
  ].join(" ").freeze

  IMAGE_UPLOAD_DEFAULTS = { compact: false, picture: nil, remove: nil, kept: nil, shows_file_name: false }.freeze

  # field: the file field (class sr-only), built by the page, which knows its name and what listens to it.
  # frame_class: the size, the shape and the corners of the frame. compact: an icon and « Importer » only, the rest
  # in a tooltip and for screen readers (a thumbnail, the token of an NPC). picture: what fills the frame once a
  # picture is saved, with remove (a button of the band, or nil); kept: a picture framed but not sent yet, shown over
  # the empty frame (hidden until then). subtitle: « ou cliquez pour la remplacer » when the page shows the picture
  # elsewhere (a map); hint: the formats and the size accepted; shows_file_name: the name of the file chosen, in a form
  # sent later
  def image_upload(field:, frame_class:, hint:, **options)
    render "shared/image_upload", field: field, frame_class: frame_class, hint: hint,
                                  **IMAGE_UPLOAD_DEFAULTS, **options.except(:subtitle).compact,
                                  subtitle: options[:subtitle] || t("shared.image_upload.click_to_choose")
  end

  def image_upload_band_classes(compact)
    BAND_CLASSES.fetch(compact ? :compact : :large)
  end

  # The name of a button of the band, shown beside its icon on a large frame
  def image_upload_band_label_classes(compact)
    compact ? "sr-only" : ""
  end

  def image_upload_tooltip(hint)
    "#{t('shared.image_upload.drop_here')} · #{hint}"
  end
end
