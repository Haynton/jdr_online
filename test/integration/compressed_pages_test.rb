require "test_helper"

# The pages leave compressed for a browser that accepts it (Rack::Deflater, config/application.rb)
class CompressedPagesTest < ActionDispatch::IntegrationTest
  test "a page leaves compressed when the browser accepts it, and plain otherwise" do
    get root_path, headers: { "Accept-Encoding" => "gzip" }
    assert_equal "gzip", response.headers["Content-Encoding"]
    assert_includes ActiveSupport::Gzip.decompress(response.body), "</html>"

    get root_path
    assert_nil response.headers["Content-Encoding"]
  end
end
