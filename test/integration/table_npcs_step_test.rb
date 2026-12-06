require "test_helper"
require "turbo/broadcastable/test_helper"

# The step "NPCs and enemies" of a table: an empty list at first, creatures copied from the bestiary (as many as asked,
# named like the entry), an NPC created, changed, shown to the players and deleted in its window, never a player character
class TableNpcsStepTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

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

  test "a creature added from the bestiary is copied as many times as asked, named like it, the bestiary staying open" do
    get game_table_bestiary_path(@game_table), headers: BESTIARY_HEADERS
    assert_select "form:has(input[name=catalog_key][value=goblin-warrior]) input[name=quantity][value='1'][min='1'][max='20']"
    assert_select "button[aria-label='Augmenter le nombre de Guerrier gobelin'][hidden]"

    post game_table_npcs_path(@game_table), params: { catalog_key: "goblin-warrior" }, headers: BESTIARY_HEADERS
    assert_includes response.body, "Ajouté à la table : Guerrier gobelin."
    post game_table_npcs_path(@game_table), params: { catalog_key: "goblin-warrior", quantity: "2" },
                                            headers: BESTIARY_HEADERS

    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, %(target="cast-list")
    # The list of the panel of the game room too, when the bestiary is opened from the game
    assert_includes response.body, %(target="game-room-npc-list")
    assert_includes response.body, "Ajoutés à la table : 2 × Guerrier gobelin."
    goblins = @game_table.npcs.to_a
    assert_equal ["Guerrier gobelin"] * 3, goblins.map(&:name)
    assert_equal 3, goblins.map(&:id).uniq.size
    assert goblins.all?(&:monster?)
    assert goblins.none?(&:visible_to_players)
    assert_equal({ "current" => 10, "max" => 10 }, goblins.first.sheet["hp"])
    assert_equal "Cimeterre", goblins.first.sheet["attacks"].first["name"]
  end

  test "never more than the bestiary allows at once, never none" do
    post game_table_npcs_path(@game_table), params: { catalog_key: "goblin-warrior", quantity: "500" }
    assert_equal Catalogs::CreatureCopier::QUANTITY_MAX, @game_table.npcs.count

    post game_table_npcs_path(@game_table), params: { catalog_key: "goblin-warrior", quantity: "-3" }
    assert_equal Catalogs::CreatureCopier::QUANTITY_MAX + 1, @game_table.npcs.count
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

  test "a new NPC offers no choice between copies and one character: each creature stands once a map" do
    get new_game_table_npc_path(@game_table), headers: NPC_HEADERS

    assert_select "input[name='npc[one_of_a_kind]']", count: 0
    assert_select "input[name=copy_of]", count: 0
    post game_table_npcs_path(@game_table), headers: NPC_HEADERS,
                                            params: { npc: { name: "Grishnak", kind: "monster" } }
    assert @game_table.npcs.exists?(name: "Grishnak")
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

  test "the list of « Préparer ma campagne » shows the NPCs and enemies together, without a crown" do
    @game_table.characters.create!(kind: :npc, name: "Hobb")
    Catalogs::CreatureCopier.new(@game_table).call("goblin-warrior")
    get game_table_preparation_path(@game_table, tab: "npcs")

    assert_equal(["PNJ et ennemis"], css_select("#cast-list h2").map { |title| title.text.strip })
    assert_select "#cast-list a[href*='copy_of=']", count: 0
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

  test "its window asks the maximum of its hit points, without any help; saving keeps what it has left" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin",
                                            sheet: { "hp" => { "current" => 4, "max" => 7 } })

    get edit_game_table_npc_path(@game_table, goblin), headers: NPC_HEADERS
    assert_select "label", text: "Points de vie max"
    assert_select "[data-help-bubble-target], [data-info-notes-target]", count: 0

    patch game_table_npc_path(@game_table, goblin), params: { npc: { name: "Gobelin chef", sheet: { "hp" => "12" } } }
    assert_equal({ "current" => 4, "max" => 12 }, goblin.reload.sheet["hp"])

    patch game_table_npc_path(@game_table, goblin), params: { npc: { sheet: { "hp" => "3" } } }
    assert_equal({ "current" => 3, "max" => 3 }, goblin.reload.sheet["hp"])
  end

  test "a creature unhurt stays unhurt at its new maximum" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin",
                                            sheet: { "hp" => { "current" => 7, "max" => 7 } })
    patch game_table_npc_path(@game_table, goblin), params: { npc: { sheet: { "hp" => "10" } } }
    assert_equal({ "current" => 10, "max" => 10 }, goblin.reload.sheet["hp"])
  end

  test "saving its sheet keeps its temporary hit points, set in « En jeu » and never in the form" do
    temporary = { "key" => "temp_hp", "label" => "Points de vie temporaires", "type" => "resource",
                  "absorbs_damage_for" => "hp", "internal" => true, "section" => "Combat" }
    @game_table.sheet_template.update!(npc_fields: { "fields" => NPC_FIELDS + [temporary] })
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin",
                                            sheet: { "hp" => { "current" => 7, "max" => 7 },
                                                     "temp_hp" => { "current" => 5, "max" => 5 } })

    patch game_table_npc_path(@game_table, goblin), params: { npc: { sheet: { "hp" => "7", "armor_class" => "13" } } }

    sheet = goblin.reload.sheet
    assert_equal [13, { "current" => 5, "max" => 5 }], [sheet["armor_class"], sheet["temp_hp"]]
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
    goblin = Catalogs::CreatureCopier.new(@game_table).call("goblin-warrior").sole
    get game_table_preparation_path(@game_table, tab: "npcs")

    assert_select "li", text: /Guerrier gobelin\s*Ennemi · FP 1\/4 · CA 15 · PV 10/
    assert_select "#cast-list input[role=switch]", count: 0
    patch game_table_npc_path(@game_table, goblin), params: { npc: { visible_to_players: "1" } }
    assert_not goblin.reload.visible_to_players

    delete game_table_npc_path(@game_table, goblin), headers: NPC_HEADERS
    assert_empty @game_table.npcs
  end

  test "an NPC saved or deleted in its window of the game room is sent to the parts that show it, never a reload" do
    goblin = Catalogs::CreatureCopier.new(@game_table).call("goblin-warrior").sole
    in_the_room = NPC_HEADERS.merge("X-Table-Language" => "1")

    streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      patch game_table_npc_path(@game_table, goblin), params: { npc: { name: "Gobelin chef" } }, headers: in_the_room
    end
    assert_no_match "refresh", response.body
    assert_includes streams.map { |stream| stream["target"] }, "game-room-npc-list"

    streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      delete game_table_npc_path(@game_table, goblin), headers: in_the_room
    end
    assert_no_match "refresh", response.body
    assert_select streams.find { |stream| stream["target"] == "game-room-npc-list" }, "li", count: 0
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
