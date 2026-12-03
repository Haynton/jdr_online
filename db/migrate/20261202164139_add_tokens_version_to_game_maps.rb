class AddTokensVersionToGameMaps < ActiveRecord::Migration[8.1]
  def change
    add_column :game_maps, :tokens_version, :bigint, default: 0, null: false
  end
end
