# app/services/ticket_tool.rb
module Tools
  class TicketTool
    def self.create_ticket(user:, order:, issue:)
      Ticket.create!(
        user: user,
        order: order,
        issue: issue,
        status: "open"
      )
    end
  end
end
