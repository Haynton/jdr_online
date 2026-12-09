# The damage a saving throw decides (a dragon's breath, a spell): written as the bestiary writes it (« 16d6 feu »),
# rolled once when everyone asked has rolled, all of it on a failure, half of it on a success when half_on_success
class AddDamageToRollRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :roll_requests, :damage, :string
    add_column :roll_requests, :half_on_success, :boolean, default: false, null: false
  end
end
