# Makes a character one of a kind from an NPC or an enemy put as copies (decision of 30 November: « Gobelin » becomes
# « Grishnak, chef gobelin », who keeps his sheet from one map to the other): its name, its role, its sheet, the notes
# of the game master and the picture of its tokens, on a new character of the same table, not saved. The window of a
# new NPC opens with it, to rename it; nothing is created until it is saved. The copies already put stay as they are
class OneOfAKindNpcCopier
  def initialize(npc)
    @npc = npc
  end

  def call
    copy = @npc.game_table.characters.build(kind: @npc.kind, name: @npc.name, sheet: @npc.sheet.deep_dup,
                                            gm_notes: @npc.gm_notes, visible_to_players: false, one_of_a_kind: true)
    copy.avatar.attach(@npc.avatar.blob) if @npc.avatar.attached?
    copy
  end
end
