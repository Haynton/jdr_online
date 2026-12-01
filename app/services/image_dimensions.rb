# The width and the height of a PNG, JPEG or WebP picture, read in its header: the server has no image library
# (libvips is not installed, decision of 30 November), and a few bytes are enough. Gives nil for anything else, or for
# a header it cannot read. The file is read from its start and put back there, for Active Storage to send it next.
#   ImageDimensions.new(uploaded_file).call # => [1600, 640]
class ImageDimensions
  PNG_SIGNATURE = "\x89PNG\r\n\x1A\n".b
  JPEG_SIGNATURE = "\xFF\xD8".b
  # The frames of a JPEG that hold its size (Start Of Frame), all but C4, C8 and CC, which share their range
  JPEG_SIZE_MARKERS = ((0xC0..0xCF).to_a - [0xC4, 0xC8, 0xCC]).freeze
  # The markers of a JPEG that stand alone, without a length after them
  JPEG_STANDALONE_MARKERS = ([0x01] + (0xD0..0xD9).to_a).freeze
  # Enough of the first chunk of a WebP for each of its three forms (VP8, VP8L, VP8X)
  WEBP_HEADER_SIZE = 30

  # file: a file sent by a form (its Tempfile is read), or any IO
  def initialize(file)
    @io = file.respond_to?(:to_io) ? file.to_io : file
  end

  def call
    @io.rewind
    dimensions_by_format
  rescue IOError, SystemCallError
    nil
  ensure
    @io.rewind
  end

  private

  def dimensions_by_format
    start = read_bytes(12)
    @io.rewind
    return png_dimensions if start.start_with?(PNG_SIGNATURE)
    return jpeg_dimensions if start.start_with?(JPEG_SIGNATURE)

    webp_dimensions if start[0, 4] == "RIFF" && start[8, 4] == "WEBP"
  end

  # The chunk IHDR comes first, its width and height on 4 bytes each (big-endian)
  def png_dimensions
    header = read_bytes(24)
    return unless header.bytesize == 24 && header[12, 4] == "IHDR"

    header[16, 8].unpack("NN")
  end

  # A JPEG is a list of segments: the size is in the first frame (SOF), after any metadata (EXIF, colour profile)
  def jpeg_dimensions
    @io.read(2)
    while (marker = next_jpeg_marker)
      return jpeg_frame_dimensions if JPEG_SIZE_MARKERS.include?(marker)

      skip_jpeg_segment unless JPEG_STANDALONE_MARKERS.include?(marker)
    end
  end

  # The byte after 0xFF (more 0xFF may pad before it); nil at the end of the file or where no marker starts
  def next_jpeg_marker
    return unless read_bytes(1) == "\xFF".b

    marker = read_bytes(1)
    marker = read_bytes(1) while marker == "\xFF".b
    marker.ord unless marker.empty?
  end

  def skip_jpeg_segment
    length = read_bytes(2)
    return @io.seek(0, IO::SEEK_END) if length.bytesize < 2

    @io.seek(length.unpack1("n") - 2, IO::SEEK_CUR)
  end

  # Its length (2 bytes), its precision (1 byte), then the height and the width (2 bytes each)
  def jpeg_frame_dimensions
    frame = read_bytes(7)
    return unless frame.bytesize == 7

    height, width = frame[3, 4].unpack("nn")
    [width, height]
  end

  # Lossy (VP8 ), lossless (VP8L) or extended (VP8X): each writes its size its own way
  def webp_dimensions
    header = read_bytes(WEBP_HEADER_SIZE)
    return unless header.bytesize == WEBP_HEADER_SIZE

    case header[12, 4]
    when "VP8 " then header[26, 4].unpack("vv").map { |size| size & 0x3FFF }
    when "VP8L" then lossless_webp_dimensions(header[21, 4].unpack1("V"))
    when "VP8X" then [header[24, 3], header[27, 3]].map { |size| "#{size}\0".unpack1("V") + 1 }
    end
  end

  # Two numbers of 14 bits, each one less than the size
  def lossless_webp_dimensions(bits)
    [(bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1]
  end

  def read_bytes(count)
    @io.read(count).to_s.b
  end
end
