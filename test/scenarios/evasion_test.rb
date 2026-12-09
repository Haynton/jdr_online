require "test_helper"

# Evasion of the rogue and the monk of level 7 (SRD 5.2.1), declared by the template on the save of Dexterity
# (character_fields.dice_rolls.save_damage, RollRequests::SaveDamageShare): against a breath a success halves, no damage
# on a success and half on a failure. Pip, a halfling thief of level 7, and Grom, a fighter, before a dragon's breath
class EvasionTest < ActionDispatch::IntegrationTest
  include RuleScenarioTable

  setup do
    build_the_table(starting_level: 7)
    @pip_player, @pip = add_hero("Pip", class_name: "Roublard", subclass: "Voleur", background: "Criminel",
                                        species: "Halfelin", size: "Petite", items: %w[rapier],
                                        scores: { strength: 8, dexterity: 16, constitution: 14, intelligence: 12,
                                                  wisdom: 12, charisma: 10 })
    @grom_player, @grom = add_hero("Grom", class_name: "Guerrier", background: "Soldat", species: "Humain",
                                           items: %w[longsword],
                                           scores: { strength: 16, dexterity: 12, constitution: 16, intelligence: 8,
                                                     wisdom: 12, charisma: 10 })
    place(@pip, 10, 10)
    place(@grom, 11, 10)
  end

  test "a success takes nothing, the feed names Evasion; Grom, without it, takes half" do
    pip_before, grom_before = current_hit_points(@pip), current_hit_points(@grom)
    request = ask_a_breath(half_on_success: "1")
    answer(request, @pip, 20)
    answer(request, @grom, 20, 6, 6, 6, 6)

    assert_equal pip_before, current_hit_points(@pip)
    assert_equal grom_before - 12, current_hit_points(@grom)
    avoided = @game_table.chat_messages.find_by!(event_key: "save_damage_avoided")
    assert_includes feed_text(avoided), "Pip réussit son jet (Dérobade) : aucun dégât"
  end

  test "a failure takes half, said in the feed" do
    before = current_hit_points(@pip)
    request = ask_a_breath(half_on_success: "1", participations: [@pip])
    answer(request, @pip, 1, 6, 6, 6, 6)

    assert_equal before - 12, current_hit_points(@pip)
    assert_includes feed_text, "Pip rate son jet (Dérobade) et perd <strong>12</strong> PV"
  end

  test "against a damage a success does not halve, Evasion changes nothing" do
    before = current_hit_points(@pip)
    request = ask_a_breath(half_on_success: "0", participations: [@pip])
    answer(request, @pip, 1, 6, 6, 6, 6)

    assert_equal before - 24, current_hit_points(@pip)
  end

  private

  def ask_a_breath(half_on_success:, participations: [@pip, @grom])
    game_master = @game_table.participations.game_master.first
    RollRequests::Sender.new(game_master, participation_ids: participations.map(&:participation_id),
                                          field_key: "dexterity_save", difficulty: 15, damage: "4d6 feu",
                                          half_on_success:).call
  end

  # The d20 of the save, then the dice of the damage once the last one rolled
  def answer(request, character, *faces)
    roll_answer = request.answers.find { |candidate| candidate.participation_id == character.participation_id }
    RollRequests::AnswerRoller.new(roll_answer.participation, roll_answer, random: FixedDice.new(*faces)).call
  end
end
