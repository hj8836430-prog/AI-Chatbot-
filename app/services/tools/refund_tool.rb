# app/services/tools/refund_tool.rb
class RefundTool
  def self.create_refund(order)
    # For now simple simulation
    {
      status: "success",
      message: "Refund initiated for order ##{order.id}"
    }
  end
end
