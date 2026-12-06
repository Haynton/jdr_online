class AddPurposeToRollRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :roll_requests, :purpose, :string
  end
end
