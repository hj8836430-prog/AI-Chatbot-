class AddRefundAndReturnToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :refund, :string, default: "refund_not_initiated"
    add_column :orders, :return_status, :string, default: "return_not_initiated"
  end
end
