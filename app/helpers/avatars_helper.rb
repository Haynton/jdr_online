# What a picker of an avatar shows and where it sends (shared/_avatar_picker): the account's, in Settings › Account,
# round like the avatar of the navigation; a character's, at the first step of its creation and on its page "Change",
# square like its picture on the sheet. Both send to the same address: PATCH a new picture, DELETE to remove it
module AvatarsHelper
  # The side of the square the page sends (avatar_cropper_controller.js): sharp up to 192 px on a fine screen
  AVATAR_OUTPUT_SIZE = 384

  # The cropping window (shared/avatar_picker/_crop_dialog) by the shape of its frame: round for an account, square for
  # a character, as each is shown; 5:2 for the cover of a table (CustomCover), in a wider window. The frame lies in
  # the stage, 24 px from its edges (p-6): its size, read by avatar_cropper_controller.js, is the one drawn here
  CROP_SHAPES = {
    circle: { dialog: "w-[min(400px,calc(100vw-1.5rem))]", stage: "size-72", frame: "aspect-square rounded-full" },
    square: { dialog: "w-[min(400px,calc(100vw-1.5rem))]", stage: "size-72", frame: "aspect-square rounded-2xl" },
    cover: { dialog: "w-[min(720px,calc(100vw-1.5rem))]", stage: "w-full", frame: "aspect-[5/2] rounded-lg" }
  }.freeze

  def crop_shape_classes(picker, part)
    CROP_SHAPES.fetch(picker[:shape]).fetch(part)
  end

  # Its title and its help: those of an avatar (« placer le visage »), or the ones the picker gives
  def crop_dialog_text(picker, key)
    picker.fetch(:"crop_#{key}") { t("shared.avatar_picker.crop_#{key}") }
  end

  # Every picker draws the same frame (shared/_image_upload, decision of 1 December), its size and its shape by the
  # place it takes: large on the step « Votre héros » (portrait), the width of a narrow column (column: the page
  # « Change » of a character, a template without steps), round like the avatar of the navigation (round: the
  # account), 144 px beside the name of an NPC (token). A small frame is compact: an icon and « Importer », the
  # formats in its tooltip and for screen readers, never written under it (Anthony's decision)
  PICKER_FRAMES = {
    portrait: { frame: "aspect-square w-[clamp(12.5rem,32vh,17.5rem)] rounded-xl", compact: false },
    column: { frame: "aspect-square w-full rounded-xl", compact: true },
    round: { frame: "size-28 rounded-full", compact: true },
    token: { frame: "size-36 rounded-xl", compact: true }
  }.freeze
  # The layouts a character's picker may ask again when it sends a picture (Characters::AvatarsController)
  CHARACTER_PICKER_LAYOUTS = %i[column portrait].freeze

  def avatar_picker_frame(picker, key)
    PICKER_FRAMES.fetch(picker[:layout]).fetch(key)
  end

  # The formats: a square one is best for a character or an NPC, cut round on its token
  def avatar_picker_hint(picker)
    key = picker[:shape] == :square ? "square_hint" : "hint"
    t("shared.avatar_picker.#{key}", count: HasAvatar::AVATAR_MAX_SIZE / 1.megabyte)
  end

  def account_avatar_picker(user, error: nil)
    { id: "account-avatar", url: settings_avatar_path, param: "user[avatar]", shape: :circle, layout: :round,
      attached: user.avatar.attached?, error: error,
      preview: render("shared/avatar", user: user, css_class: "size-full text-3xl") }
  end

  def character_avatar_picker(character, error: nil, layout: :column)
    { id: "character-avatar", url: character_avatar_address(character, layout), param: "character[avatar]",
      shape: :square, layout: layout, attached: character.avatar.attached?, error: error,
      preview: render("characters/avatar", character: character, css_class: "size-full") }
  end

  # The picture of the tokens of an NPC, a square frame beside its name
  def npc_avatar_picker(npc, error: nil)
    { id: "npc-avatar", url: game_table_npc_avatar_path(npc.game_table, npc), param: "character[avatar]",
      shape: :square, layout: :token, attached: npc.avatar.attached?, error: error,
      preview: render("characters/avatar", character: npc, css_class: "size-full") }
  end

  # A draft by its table (it may not be saved yet: Characters::AvatarsController saves it), a complete one by itself.
  # The layout goes with it, for the picker the answer puts back
  def character_avatar_address(character, layout = :column)
    options = layout == :column ? {} : { layout: layout }
    if character.draft?
      game_table_character_avatar_path(character.game_table, options)
    else
      character_avatar_path(character, options)
    end
  end
end
