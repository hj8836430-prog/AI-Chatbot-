# app/services/tools/order_tool.rb

module Tools
  class OrderTool
  def self.find_order(order_id)
    Order.find_by(id: order_id)
  end

  def self.latest_order(user)
     Order.where(user_id: user.id).order(created_at: :desc).first
  end

  def self.recent_orders(user)
    Order.where(user_id: user.id).order(created_at: :desc)
  end
  end
end
