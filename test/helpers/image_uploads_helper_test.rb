require "test_helper"

# The frame of every picture to send (shared/_image_upload): empty, the dashed drop zone that is the label of its field;
# filled, the picture and its band « Changer », « Retirer »
class ImageUploadsHelperTest < ActionView::TestCase
  setup { I18n.locale = :fr }
  teardown { I18n.locale = I18n.default_locale }

  test "an empty frame is the label of its field and says a picture may be dropped on it" do
    render html: upload

    assert_select "div[data-controller=image-drop].size-40 > label" do
      assert_select "input[type=file][name=picture]"
      assert_select "span", text: "Déposez une image ici"
      assert_select "span", text: "ou cliquez pour en choisir une"
      assert_select "span", text: "PNG, 2 Mo au plus."
    end
  end

  test "a small frame says « Importer », the rest in its tooltip and for screen readers" do
    render html: upload(compact: true)

    assert_select "label[title='Déposez une image ici · PNG, 2 Mo au plus.']" do
      assert_select "span[aria-hidden=true]", text: "Importer"
      assert_select "span.sr-only", text: "Déposez une image ici · PNG, 2 Mo au plus."
    end
  end

  test "a filled frame shows its picture and the band that changes or removes it" do
    render html: upload(picture: tag.img(src: "/portrait.png", alt: ""), remove: { type: "submit", form: "removal" })

    assert_select "img[src='/portrait.png']"
    assert_select "label", text: /Changer/ do
      assert_select "input[type=file][name=picture]"
    end
    assert_select "button[type=submit][form=removal]", text: /Retirer/
    assert_select "span", text: "Déposez une image ici", count: 0
  end

  test "a form sent later writes the name of the file chosen" do
    render html: upload(shows_file_name: true)

    assert_select "[role=status][data-image-drop-target=fileName]"
  end

  private

  def upload(**)
    view.image_upload(field: file_field_tag("picture", class: "sr-only"), frame_class: "size-40 rounded-xl",
                      hint: "PNG, 2 Mo au plus.", **)
  end
end
