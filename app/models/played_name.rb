# How the names of a table are compared (decision of 1 December): without the case nor the accents, « Élise », « elise »
# and « ELISE » are the same name. Two player characters of a table never share one, and « MJ » / « GM » are kept for
# the game master (CharacterName): « /mp Élise » always finds one person (PrivateMessageCommand).
# The accents are taken off the letters (Unicode decomposition: « É » is « E » and an accent over it), never the
# letters themselves: I18n.transliterate wrote any letter outside the Latin alphabet as « ? », and two names in
# Japanese or Russian of the same length were the same name (Julien's review of 1 December). Only the accents of the
# Latin, Greek and Cyrillic letters (the block of the combining diacritical marks): in other scripts, such a sign
# changes the letter or its sound (« が » is not « か », « कुमार » is not « कमार »)
module PlayedName
  ACCENTS = /[\u0300-\u036f]/

  def self.key(name)
    name.to_s.unicode_normalize(:nfkd).gsub(ACCENTS, "").downcase.squish
  end

  # The name of the game master in every language of the application
  def self.game_master_names
    I18n.available_locales.map { |language| I18n.t("game_tables.roles.game_master", locale: language) }
  end

  def self.reserved?(name)
    game_master_names.map { |reserved| key(reserved) }.include?(key(name))
  end
end
