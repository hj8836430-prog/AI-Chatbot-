class OrderMailer < ApplicationMailer
  default from: "support@yourapp.com"

  def return_initiated(order)
    @order = order
    mail(
      to: @order.user.email,
      subject: "Return Initiated for Order ##{@order.id}"
    )
  end

  def refund_initiated(order)
    @order = order
    mail(
      to: @order.user.email,
      subject: "Refund Initiated for Order ##{@order.id}"
    )
  end

  def order_cancelled(order)
    @order = order
    mail(
      to: @order.user.email,
      subject: "Order ##{@order.id} Cancelled"
    )
  end

  def ticket_created(ticket)
    @ticket = ticket
    mail(
      to: @ticket.user.email,
      subject: "Support Ticket ##{@ticket.id} Created"
    )
  end
end
