require "test_helper"

# The page « Préparer ma campagne » (GameTables::PreparationsController): its tiles and what they say the table holds,
# the content of each tab, its game master only; and what « Mes tables » shows of it
class CampaignPreparationTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier

  NPC_FIELDS = [{ "key" => "challenge", "label" => "Facteur de puissance", "type" => "choice",
                  "options" => %w[0 1], "section" => "Identité" }].freeze

  setup do
    @game_master = User.create!(email: "gm@example.com", username: "othna", password: TEST_PASSWORD, locale: "fr")
    @sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @sheet_template.update!(npc_fields: { "fields" => NPC_FIELDS })
    @sheet_template.catalog_entries.create!(kind: "monster", key: "wolf", name: "Loup",
                                            properties: { "challenge" => "0" })
    @game_table = GameTableCreator.new(user: @game_master, attributes: { name: "La Crypte" },
                                       sheet_template: @sheet_template).call
    sign_in @game_master
  end

  test "the page opens on the NPCs and enemies, its tiles saying the table holds the template as it is" do
    get game_table_preparation_path(@game_table)

    assert_response :success
    assert_select "h1", text: "Préparer ma campagne"
    assert_select "nav[aria-label=?]", "Ce que vous préparez" do
      assert_select "a[aria-current=page][href=?]", game_table_preparation_path(@game_table, tab: "npcs"),
                    text: /PNJ et ennemis.*Bestiaire du modèle/m
      assert_select "a[href=?]", game_table_preparation_path(@game_table, tab: "catalog"),
                    text: /Sorts et objets.*Catalogue du modèle/m
      assert_select "a[href=?]", game_table_preparation_path(@game_table, tab: "maps"), text: /Cartes.*Aucune/m
      assert_select "a[href=?][data-turbo-frame=table_settings]",
                    game_table_table_setting_path(@game_table, "characters"), text: /Règles/
    end
    assert_select "a[href=?][data-turbo-frame=bestiary_dialog]", game_table_bestiary_path(@game_table)
    assert_select "dialog#table-settings-dialog"
  end

  test "the tiles say what the table adds to its template" do
    Catalogs::CreatureCopier.new(@game_table).call("wolf")
    @game_table.catalog_entries.create!(kind: "spell", key: "fire-bolt", name: "Trait de feu ardent",
                                        properties: { "level" => 0, "school" => "Évocation", "classes" => %w[Mage] })
    @game_table.catalog_entries.create!(kind: "spell", key: "rune", name: "Rune",
                                        properties: { "level" => 1, "school" => "Évocation", "classes" => %w[Mage] })
    @game_table.catalog_entries.create!(kind: "spell", key: "shield", name: "Bouclier",
                                        properties: { "level" => 1, "school" => "Évocation", "classes" => %w[Mage] })
    # Copied then turned off: removed, not modified
    @game_table.update!(disabled_catalog_keys: { "spell" => %w[light shield] })

    get game_table_preparation_path(@game_table)

    assert_select "a[href=?]", game_table_preparation_path(@game_table, tab: "npcs"), text: /1 ajouté/
    assert_select "a[href=?]", game_table_preparation_path(@game_table, tab: "catalog"),
                  text: /1 modifié · 1 ajouté · 2 retirés/
  end

  test "a creature added from the bestiary draws the tiles again, with what the table holds now" do
    post game_table_npcs_path(@game_table), params: { catalog_key: "wolf" },
                                            headers: { "Turbo-Frame" => GameTables::NpcDialogHelper::BESTIARY_FRAME }

    assert_includes response.body, %(action="replace" target="preparation-tiles")
    assert_includes response.body, "1 ajouté"
  end

  test "the tab of the spells and items keeps its own tabs on the page" do
    get game_table_preparation_path(@game_table, tab: "catalog", kind: "item")

    assert_response :success
    item_tab = game_table_preparation_path(@game_table, tab: "catalog", kind: "item")
    assert_select "a[aria-current=page][href=?]", item_tab, text: "Objets"
    assert_select "a[href=?]", game_table_preparation_path(@game_table, tab: "catalog", kind: "spell"), text: "Sorts"
    assert_select "dialog#catalog-picker-dialog"
  end

  test "the tab of the maps creates or imports a map" do
    get game_table_preparation_path(@game_table, tab: "maps")

    assert_response :success
    assert_select "form[action=?] button", game_table_game_maps_path(@game_table), text: /Créer une carte/
    assert_select "a[href=?][data-turbo-frame=map_dialog]", new_game_table_game_map_path(@game_table)
  end

  test "an unknown tab opens the NPCs and enemies" do
    get game_table_preparation_path(@game_table, tab: "anything")

    assert_select "a[aria-current=page][href=?]", game_table_preparation_path(@game_table, tab: "npcs")
  end

  test "a player of the table gets a 404" do
    player = User.create!(email: "player@example.com", username: "luara", password: TEST_PASSWORD)
    @game_table.participations.create!(user: player, role: :player)
    sign_in player

    get game_table_preparation_path(@game_table)
    assert_response :not_found
  end

  test "a switch of the catalog brings back to the page it was used on" do
    page = game_table_preparation_path(@game_table, tab: "catalog")
    patch game_table_catalog_entry_offer_path(@game_table, "light", kind: "spell"), params: { offered: "0" },
                                                                                    headers: { "Referer" => page }

    assert_redirected_to page
    assert_equal %w[light], @game_table.reload.disabled_catalog_keys["spell"]
  end

  test "for a draft, the page is the last step of the creation: finish it, join only once it is ready" do
    get game_table_preparation_path(@game_table)

    assert_select "ol[aria-label] > li[aria-current=step]", text: /Préparer ma campagne/
    assert_select "nav#side-nav", count: 0
    assert_select "form[action=?] button", game_table_preparation_path(@game_table), text: "Terminer la création"
    assert_select "button[disabled][title=?]", "Terminez d'abord la création", text: "Rejoindre la partie"
    assert_select "a[href=?]", game_table_path(@game_table), count: 0

    patch game_table_preparation_path(@game_table)
    assert_redirected_to game_table_preparation_path(@game_table, finished: 1)
    assert_not @game_table.reload.draft?
    follow_redirect!
    assert_select "button[disabled]", text: /Table prête/
    assert_select "a[href=?]", game_table_path(@game_table), text: "Rejoindre la partie"
  end

  test "for a table ready, the page is a page of the app, with no step to finish" do
    @game_table.finish_creation!
    get game_table_preparation_path(@game_table)

    assert_select "nav#side-nav"
    assert_select "ol[aria-label]", count: 0
    assert_select "button", text: "Terminer la création", count: 0
  end

  test "a player cannot finish the creation" do
    player = User.create!(email: "lia@example.com", username: "lia", password: TEST_PASSWORD)
    @game_table.participations.create!(user: player, role: "player")
    sign_in player

    patch game_table_preparation_path(@game_table)
    assert_response :not_found
    assert_predicate @game_table.reload, :draft?
  end

  test "« Mes tables » shows its game master the way to prepare and what the table holds" do
    get game_tables_path

    assert_select "a[href=?]", game_table_preparation_path(@game_table), text: /Préparer ma campagne/
    assert_select "section[aria-labelledby=preparation-summary-title]" do
      assert_select "h2", text: "Dans cette table"
      # Its facts come in a lazy frame: never counted where the summary is hidden
      assert_select "turbo-frame[id=?][loading=lazy][src=?]", dom_id(@game_table, :preparation_summary),
                    game_table_preparation_summary_path(@game_table)
    end

    get game_table_preparation_summary_path(@game_table)
    assert_select "turbo-frame[id=?]", dom_id(@game_table, :preparation_summary) do
      assert_select "dd", text: "Fantasy"
      assert_select "a[href=?]", game_table_preparation_path(@game_table, tab: "maps"), text: "Aucune"
      assert_select "a", text: /Aucun joueur/
    end
  end

  test "the facts of the summary are for the game master of the table only" do
    player = User.create!(email: "player@example.com", username: "luara", password: TEST_PASSWORD)
    @game_table.participations.create!(user: player, role: :player)
    sign_in player

    get game_table_preparation_summary_path(@game_table)
    assert_response :not_found
  end

  test "« Mes tables » shows a player neither the way to prepare nor the summary" do
    player = User.create!(email: "player@example.com", username: "luara", password: TEST_PASSWORD)
    @game_table.finish_creation!
    @game_table.participations.create!(user: player, role: :player)
    sign_in player

    get game_tables_path
    assert_select "a[href=?]", game_table_preparation_path(@game_table), count: 0
    assert_select "section[aria-labelledby=preparation-summary-title]", count: 0
  end

  test "a table of « Plateau libre » shows neither a bestiary nor spells and items, only its NPCs and its maps" do
    free_board = SheetTemplates::Loader.new(Rails.root.join("db/seeds/sheet_templates/free_board.fr.json")).call
    free_table = GameTableCreator.new(user: @game_master, attributes: { name: "Le Plateau" },
                                      sheet_template: free_board).call

    get game_table_preparation_path(free_table, tab: "catalog")

    assert_select "h1 + p", text: /Ajoutez vos PNJ, vos ennemis et vos cartes/
    assert_select "nav[aria-label=?]", "Ce que vous préparez" do
      assert_select "a[aria-current=page][href=?]", game_table_preparation_path(free_table, tab: "npcs"),
                    text: /PNJ et ennemis.*Aucun/m
      assert_select "a[href=?]", game_table_preparation_path(free_table, tab: "catalog"), count: 0
      assert_select "a[href=?]", game_table_preparation_path(free_table, tab: "maps")
    end
    assert_select "a[href=?]", game_table_bestiary_path(free_table), count: 0
    assert_select "a[href=?]", new_game_table_npc_path(free_table), text: /Créer un PNJ/
    assert_select "#cast-list", text: /Créez vos propres personnages et créatures/
  end

  test "the summary of « Mes tables » leaves out the spells and items of a table of « Plateau libre »" do
    free_board = SheetTemplates::Loader.new(Rails.root.join("db/seeds/sheet_templates/free_board.fr.json")).call
    free_table = GameTableCreator.new(user: @game_master, attributes: { name: "Le Plateau" },
                                      sheet_template: free_board).call

    get game_table_preparation_summary_path(free_table)

    assert_select "dt", text: "PNJ et ennemis"
    assert_select "dt", text: "Sorts et objets", count: 0
  end
end
