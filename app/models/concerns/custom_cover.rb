# A cover of their own for a table, sent by its game master in place of one of the app (decision of 30 November). It
# is shown where the others are (the top of « Mes tables », the cards in ogive, the thumbnails), all cut to fill their
# frame (object-cover): to look the same as them, it has their shape, 5:2 (1600 x 640 px). The page frames it in that
# shape before sending it (avatar_cropper_controller.js, 1600 x 640); a picture sent as it is (without JavaScript) is
# refused unless it has that shape already. Its width and height are read in its header (ImageDimensions): the server
# has no image library.
# Sent, it becomes the cover of the table (cover_image "custom"); a cover of the app chosen afterwards keeps it, to be
# chosen again. Taken away (remove_custom_cover, « Retirer l'image »), the table comes back to the default cover if it
# had it: a table never has a cover without a picture
module CustomCover
  extend ActiveSupport::Concern

  CUSTOM_COVER = "custom".freeze
  CUSTOM_COVER_CONTENT_TYPES = %w[image/png image/jpeg image/webp].freeze
  CUSTOM_COVER_MAX_SIZE = 3.megabytes
  # The shape of the covers of the app: width / height
  CUSTOM_COVER_RATIO = Rational(5, 2)
  # 2 %: a picture framed by hand to 1599 x 640 is accepted, a picture of 16:9 (1.78) is not
  CUSTOM_COVER_RATIO_TOLERANCE = 0.02
  # What the page sends (avatar_cropper_controller.js): as wide as the covers of the app
  CUSTOM_COVER_OUTPUT_WIDTH = 1600
  CUSTOM_COVER_OUTPUT_HEIGHT = 640

  included do
    has_one_attached :custom_cover
    # « Retirer l'image », a hidden field of the forms of the table
    attribute :remove_custom_cover, :boolean, default: false

    before_validation :choose_custom_cover_sent, if: :custom_cover_sent?
    before_validation :forget_custom_cover, if: -> { remove_custom_cover && !custom_cover_sent? }
    validate :check_custom_cover, if: :custom_cover_sent?
    validate :custom_cover_chosen_with_its_picture
  end

  def custom_cover_chosen?
    cover_image == CUSTOM_COVER
  end

  private

  def custom_cover_sent?
    attachment_changes.key?("custom_cover") && custom_cover.attached?
  end

  # Purged once the table is saved (has_one_attached, dependent: :purge_later)
  def forget_custom_cover
    self.custom_cover = nil
    self.cover_image = self.class::DEFAULT_COVER_IMAGE if custom_cover_chosen?
  end

  def choose_custom_cover_sent
    @cover_image_before_custom = cover_image unless custom_cover_chosen?
    self.cover_image = CUSTOM_COVER
  end

  # Refused, the form comes back with the cover chosen before: « Votre image » has no picture to show
  def check_custom_cover
    add_custom_cover_error
    self.cover_image = @cover_image_before_custom || cover_image_in_database if errors.include?(:custom_cover)
  end

  def add_custom_cover_error
    return errors.add(:custom_cover, :content_type) unless custom_cover_content_type_accepted?
    return errors.add(:custom_cover, :too_big, count: CUSTOM_COVER_MAX_SIZE / 1.megabyte) if custom_cover_too_big?

    errors.add(:custom_cover, :wrong_shape) unless custom_cover_has_the_shape_of_a_cover?
  end

  def custom_cover_content_type_accepted?
    CUSTOM_COVER_CONTENT_TYPES.include?(custom_cover.blob.content_type)
  end

  def custom_cover_too_big?
    custom_cover.blob.byte_size > CUSTOM_COVER_MAX_SIZE
  end

  def custom_cover_has_the_shape_of_a_cover?
    width, height = ImageDimensions.new(custom_cover_file).call
    return false unless width&.positive? && height&.positive?

    ((width.to_r / height) - CUSTOM_COVER_RATIO).abs <= CUSTOM_COVER_RATIO * CUSTOM_COVER_RATIO_TOLERANCE
  end

  # The file sent by the form (or the io given to attach, in the tests and the console), not uploaded yet
  def custom_cover_file
    attachable = attachment_changes["custom_cover"].attachable
    attachable.is_a?(Hash) ? attachable[:io] : attachable
  end

  # « custom » sent without a picture (a radio button forced, a picture never sent): the table has no such cover
  def custom_cover_chosen_with_its_picture
    return unless custom_cover_chosen? && !custom_cover.attached?

    errors.add(:cover_image, :inclusion)
  end
end
