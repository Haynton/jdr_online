require "test_helper"

class PageMetaTest < ActionDispatch::IntegrationTest
  test "the home page has a title of more than 20 characters and its sharing card" do
    get root_path, headers: { "Accept-Language" => "fr" }

    assert_select "title", "Fumble Quest · Jeu de rôle en ligne entre amis"
    assert_operator css_select("title").text.length, :>, 20
    assert_select "meta[name=description][content^='Fiches de personnage']"
    assert_select "meta[property='og:title'][content='Fumble Quest · Jeu de rôle en ligne entre amis']"
    assert_select "meta[property='og:locale'][content=fr_FR]"
    assert_select "meta[property='og:url'][content='http://www.example.com/']"
    assert_select "meta[property='og:image'][content='http://www.example.com#{PageMetaHelper::SHARE_IMAGE_PATH}']"
    assert_select "meta[name='twitter:card'][content=summary_large_image]"
  end

  test "a page with its own title keeps the name of the site after it" do
    get "/404", headers: { "Accept-Language" => "en" }

    assert_select "title", "This page cannot be found · Fumble Quest"
    assert_select "meta[property='og:locale'][content=en_US]"
  end

  test "the shared picture is served from public" do
    assert Rails.public_path.join(PageMetaHelper::SHARE_IMAGE_PATH.delete_prefix("/")).file?
  end
end
