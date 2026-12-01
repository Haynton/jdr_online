require "test_helper"

# The step "NPCs and enemies" of a table: an empty list at first, creatures copied from the bestiary (numbered when
# added again), an NPC created, changed, shown to the players and deleted in its window, never a player character
class TableNpcsStepTest < ActionDispatch::IntegrationTest
  NPC_HEADERS = { "Turbo-Frame" => GameTables::NpcDialogHelper::NPC_FRAME }.freeze
  BESTIARY_HEADERS = { "Turbo-Frame" => GameTables::NpcDialogHelper::BESTIARY_FRAME }.freeze
  NPC_FIELDS = [
    { "key" => "challenge", "label" => "Facteur de puissance", "abbreviation" => "FP", "type" => "choice",
      "options" => %w[0 1/4 1/2 1], "listed" => true, "section" => "Identité" },
    { "key" => "armor_class", "label" => "Classe d'armure", "abbreviation" => "CA", "type" => "number", "min" => 0,
      "max" => 30, "listed" => true, "section" => "Combat" },
    { "key" => "hp", "label" => "Points de vie", "abbreviation" => "PV", "type" => "resource", "listed" => true,
      "section" => "Combat" },
    { "key" => "attacks", "label" => "Attaques", "type" => "attacks", "section" => "Combat" }
  ].freeze

  setup do
    @user = User.create!(email: "gm@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.update!(npc_fields: { "fields" => NPC_FIELDS })
    add_creature(sheet_template, "goblin-warrior", "Guerrier gobelin", "1/4")
    add_creature(sheet_template, "wolf", "Loup", "1/4")
    add_creature(sheet_template, "ghoul", "Goule", "1")
    @game_table = GameTableCreator.new(user: @user, attributes: { name: "La Crypte" },
                                       sheet_template: sheet_template).call
    sign_in @user
  end

  test "the step starts empty, with the bestiary and an empty window to add NPCs" do
    get game_table_preparation_path(@game_table, tab: "npcs")

    assert_response :success
    assert_select "#preparation-tiles a[aria-current=page]", text: /PNJ et ennemis/
    assert_select "#cast-list", text: /Aucun PNJ pour l'instant/
    assert_select "a[href=?][data-turbo-frame=bestiary_dialog]", game_table_bestiary_path(@game_table)
    assert_select "a[href=?][data-turbo-frame=npc_dialog]", new_game_table_npc_path(@game_table)
  end

  test "the bestiary lists the creatures of the catalog by challenge rating, each with Add" do
    get game_table_bestiary_path(@game_table), headers: BESTIARY_HEADERS

    assert_select "turbo-frame#bestiary_dialog" do
      assert_select "h2#bestiary-dialog-title", text: "Bestiaire"
      assert_equal ["FP 1/4", "FP 1"], css_select("section h3").map(&:text)
      assert_select "li", text: /Guerrier gobelin\s*FP 1\/4 · CA 15 · PV 10/
      assert_select "button[title=?]", "Ajouter Loup"
    end
  end

  test "a creature added from the bestiary is copied, numbered when added again, the bestiary staying open" do
    post game_table_npcs_path(@game_table), params: { catalog_key: "goblin-warrior" }, headers: BESTIARY_HEADERS
    post game_table_npcs_path(@game_table), params: { catalog_key: "goblin-warrior" }, headers: BESTIARY_HEADERS

    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, %(target="cast-list")
    # The list of the panel of the game room too, when the bestiary is opened from the game
    assert_includes response.body, %(target="game-room-npc-list")
    assert_includes response.body, "Ajouté à la table : Guerrier gobelin 2."
    goblins = @game_table.npcs.to_a
    assert_equal ["Guerrier gobelin", "Guerrier gobelin 2"], goblins.map(&:name)
    assert goblins.all?(&:monster?)
    assert goblins.none?(&:visible_to_players)
    assert_equal({ "current" => 10, "max" => 10 }, goblins.first.sheet["hp"])
    assert_equal "Cimeterre", goblins.first.sheet["attacks"].first["name"]
  end

  test "a creature the table does not offer is not found" do
    @game_table.update!(disabled_catalog_keys: { "monster" => ["wolf"] })
    post game_table_npcs_path(@game_table), params: { catalog_key: "wolf" }

    assert_response :not_found
  end

  test "an NPC created in its window: its name, its role, its sheet and its attacks, the list refreshed" do
    post game_table_npcs_path(@game_table), headers: NPC_HEADERS, params: { npc: {
      name: "Aubergiste", kind: "npc", gm_notes: "Espionne pour la guilde.",
      sheet: { challenge: "0", armor_class: "10", hp: "4",
               attacks: { "0" => { name: "Gourdin", to_hit: "+2", damage: "1d4", range: "Allonge 1,50 m" },
                          "1" => { name: "", to_hit: "", damage: "", range: "" } } }
    } }

    assert_includes response.body, %(action="refresh")
    npc = @game_table.npcs.sole
    assert npc.npc?
    assert_not npc.visible_to_players
    assert_equal "Espionne pour la guilde.", npc.gm_notes
    assert_equal({ "current" => 4, "max" => 4 }, npc.sheet["hp"])
    assert_equal [{ "name" => "Gourdin", "to_hit" => 2, "damage" => "1d4", "range" => "Allonge 1,50 m" }],
                 npc.sheet["attacks"]
  end

  test "a new NPC offers copies or one character on the board, copies at first, saved as chosen" do
    get new_game_table_npc_path(@game_table), headers: NPC_HEADERS

    assert_select "input[type=radio][name='npc[one_of_a_kind]'][value=false][checked]"
    assert_select "input[type=radio][name='npc[one_of_a_kind]'][value=true]:not([checked])"
    post game_table_npcs_path(@game_table), headers: NPC_HEADERS,
                                            params: { npc: { name: "Grishnak", kind: "monster", one_of_a_kind: "true" } }
    assert_predicate @game_table.npcs.find_by!(name: "Grishnak"), :one_of_a_kind?
  end

  test "once created, the choice is no longer offered nor changed: no token is ever taken away" do
    goblin = Catalogs::CreatureCopier.new(@game_table).call("goblin-warrior")
    floors = (0..4).to_a.product((0..4).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    2.times { |column| tavern.board_tokens.create!(character: goblin, column:, row: 1) }
    get edit_game_table_npc_path(@game_table, goblin), headers: NPC_HEADERS

    assert_select "input[name='npc[one_of_a_kind]']", count: 0
    patch game_table_npc_path(@game_table, goblin), headers: NPC_HEADERS,
                                                    params: { npc: { name: goblin.name, one_of_a_kind: "true" } }
    assert_not_predicate goblin.reload, :one_of_a_kind?
    assert_equal 2, tavern.board_tokens.count
  end

  test "an NPC put as copies opens a new window to make a character one of a kind from it, created once saved" do
    goblin = Catalogs::CreatureCopier.new(@game_table).call("goblin-warrior")
    goblin.avatar.attach(io: file_fixture("map.png").open, filename: "map.png", content_type: "image/png")
    get new_game_table_npc_path(@game_table, copy_of: goblin.id), headers: NPC_HEADERS

    assert_select "input[name='npc[name]'][value=?]", goblin.name
    assert_select "#npc-dialog-title", text: "Nouveau personnage unique"
    assert_select "input[type=radio][name='npc[one_of_a_kind]']", count: 0
    assert_select "input[type=hidden][name='npc[one_of_a_kind]'][value=true]"
    assert_select "input[type=hidden][name=copy_of][value=?]", goblin.id.to_s
    assert_no_difference -> { @game_table.characters.count } do
      get new_game_table_npc_path(@game_table, copy_of: goblin.id), headers: NPC_HEADERS
    end

    post game_table_npcs_path(@game_table), headers: NPC_HEADERS, params: {
      copy_of: goblin.id, npc: { name: "Grishnak", kind: "monster", one_of_a_kind: "true" }
    }
    chief = @game_table.npcs.find_by!(name: "Grishnak")
    assert_predicate chief, :one_of_a_kind?
    assert_equal goblin.avatar.blob, chief.avatar.blob
    assert_not_predicate goblin.reload, :one_of_a_kind?
  end

  test "the window of an NPC is a compact sheet: an empty long text waits behind its button, a filled one is shown" do
    compact_fields = [
      { "key" => "strength", "label" => "Force", "type" => "ability", "modifier" => "half_above_ten", "min" => 1,
        "max" => 30, "section" => "Caractéristiques" },
      { "key" => "actions", "label" => "Actions", "type" => "text", "section" => "Capacités" },
      { "key" => "reactions", "label" => "Réactions", "type" => "text", "section" => "Capacités" }
    ]
    @game_table.sheet_template.update!(npc_fields: { "fields" => NPC_FIELDS + compact_fields })
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", sheet: { "actions" => "Cimeterre" })
    get edit_game_table_npc_path(@game_table, goblin), headers: NPC_HEADERS

    reactions = css_select("[data-folded-fields-target=field][data-key=reactions]").first
    assert_includes reactions["class"], "scripted:hidden"
    assert_select reactions, "textarea[name='npc[sheet][reactions]']"
    assert_select "button[data-folded-fields-target=opener][data-folded-fields-key-param=reactions]", text: /Réactions/
    assert_select "[data-folded-fields-target=field][data-key=actions]", count: 0
    assert_select "textarea[name='npc[sheet][actions]']", text: "Cimeterre"
    assert_select "button[data-action='number-stepper#increase'][aria-label=?]", "Augmenter Force"
  end

  test "the list of « Préparer ma campagne » shows the characters one of a kind first, the crown on the copies only" do
    @game_table.characters.create!(kind: :npc, name: "Hobb", one_of_a_kind: true)
    goblin = Catalogs::CreatureCopier.new(@game_table).call("goblin-warrior")
    get game_table_preparation_path(@game_table, tab: "npcs")

    assert_equal ["Personnages uniques", "Exemplaires"], css_select("#cast-list h2").map { |title| title.text.strip }
    assert_select "#cast-list a[href=?]", new_game_table_npc_path(@game_table, copy_of: goblin.id), count: 1
    assert_select "#cast-list a[href*='copy_of=']", count: 1
  end

  test "a new NPC takes its picture with it when it is saved; a file that is no picture refuses it" do
    get new_game_table_npc_path(@game_table), headers: NPC_HEADERS
    assert_select "#npc-form[enctype='multipart/form-data'] input[type=file][name='npc[avatar]']"

    post game_table_npcs_path(@game_table), headers: NPC_HEADERS, params: {
      npc: { name: "Grishnak", kind: "monster", avatar: fixture_file_upload("map.png", "image/png") }
    }
    assert_predicate @game_table.npcs.find_by!(name: "Grishnak").avatar, :attached?

    assert_no_difference -> { @game_table.characters.count } do
      post game_table_npcs_path(@game_table), headers: NPC_HEADERS, params: {
        npc: { name: "Faux", kind: "monster", avatar: fixture_file_upload("notes.txt", "text/plain") }
      }
    end
    assert_response :unprocessable_content
  end

  test "a refused NPC keeps its window with its errors" do
    post game_table_npcs_path(@game_table), headers: NPC_HEADERS, params: { npc: {
      name: "", sheet: { armor_class: "99", attacks: { "0" => { name: "", to_hit: "4" } } }
    } }

    assert_response :unprocessable_content
    assert_select "turbo-frame#npc_dialog" do
      assert_select "input[name='npc[sheet][armor_class]'][aria-invalid]"
      assert_select "p", text: /chaque attaque doit avoir un nom/
    end
    assert_empty @game_table.npcs
  end

  test "the list shows each NPC with its values, hidden from the players, and its window deletes it" do
    goblin = Catalogs::CreatureCopier.new(@game_table).call("goblin-warrior")
    get game_table_preparation_path(@game_table, tab: "npcs")

    assert_select "li", text: /Guerrier gobelin\s*Ennemi · FP 1\/4 · CA 15 · PV 10/
    assert_select "#cast-list input[role=switch]", count: 0
    patch game_table_npc_path(@game_table, goblin), params: { npc: { visible_to_players: "1" } }
    assert_not goblin.reload.visible_to_players

    delete game_table_npc_path(@game_table, goblin), headers: NPC_HEADERS
    assert_empty @game_table.npcs
  end

  test "a player character is never opened as an NPC, and another game master gets a 404" do
    player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: player, role: :player)
    character = @game_table.characters.create!(kind: :pc, participation: participation, name: "Elya")

    get edit_game_table_npc_path(@game_table, character)
    assert_response :not_found

    sign_in player
    get game_table_preparation_path(@game_table, tab: "npcs")
    assert_response :not_found
  end

  test "the sheet of an NPC follows the template as it is now, the copy once the template is deleted" do
    fields = NPC_FIELDS + [{ "key" => "alignment", "label" => "Alignement", "type" => "choice",
                             "options" => ["Neutre", "Sans alignement"], "section" => "Identité" }]
    @game_table.sheet_template.update!(npc_fields: { "fields" => fields })
    get new_game_table_npc_path(@game_table), headers: NPC_HEADERS

    assert_select "select[name='npc[sheet][alignment]'] option", text: "Sans alignement"
    assert_equal 4, @game_table.reload.template_snapshot.dig("npc_fields", "fields").size

    @game_table.update!(sheet_template: nil)
    assert_equal 4, @game_table.npc_sheet_fields.size
  end

  private

  def add_creature(sheet_template, key, name, challenge)
    sheet_template.catalog_entries.create!(kind: "monster", key: key, name: name, properties: {
      "challenge" => challenge, "armor_class" => 15, "hp" => { "current" => 10, "max" => 10 },
      "attacks" => [{ "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants" }]
    })
  end
end
