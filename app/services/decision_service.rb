class DecisionService
  # Route an already-classified intent to the correct handler.
  #
  # @param intent     [String]  intent label from IntentService
  # @param message    [String]  raw user message
  # @param session_id [String]
  # @param user       [User]    currently authenticated user (replaces User.first)
  # @return           [Hash]    always contains at least { reply: String }
  #
  #


  def self.handle(intent, message, session_id:, user:)
    stored_email = MemoryService.get_context(
  session_id: session_id,
  key: "user_email"
)

if stored_email && user.nil?
  user = User.find_by(email: stored_email)
end
 MemoryService.set_context(
    session_id: session_id,
    key: "last_intent",
    value: intent
  )


  otp = CredentialExtractor.extract_otp(message)

pending_contact = MemoryService.get_context(
  session_id: session_id,
  key: "pending_contact"
)

if otp && pending_contact
  if OtpService.verify(pending_contact, otp)

    user = User.find_by(email: pending_contact) ||
           User.find_by(phone: pending_contact)

    if user
      MemoryService.set_context(
        session_id: session_id,
        key: "user_email",
        value: user.email
      )
    end

    # clear pending
    MemoryService.set_context(
      session_id: session_id,
      key: "pending_contact",
      value: nil
    )

    return {
      reply: "✅ You're successfully verified! How can I help you?"
    }
  else
    return {
      reply: "Invalid or expired OTP. Please try again."
    }
  end
end

# =========================
# 2️⃣ CHECK CONTACT (EMAIL/PHONE)
# =========================
contact = CredentialExtractor.extract_contact(message)

if contact
  MemoryService.set_context(
    session_id: session_id,
    key: "pending_contact",
    value: contact
  )

  OtpService.generate(contact)

  return {
    reply: "We've sent a verification code to #{contact}. Please enter the OTP."
  }
end

        protected_intents = [
      "order_status",
      "delivery_estimate",
      "tracking_info",
      "cancel_order",
      "return_initiate",
      "refund_status",
      "order_lookup_missing_info"
    ]

    if protected_intents.include?(intent) && user.nil?
      return {
        reply: "Please provide your registered email or phone number to continue."
      }
    end

    case intent
    when "order_status"
      handle_order_status(message, session_id, user)
    when "delivery_estimate"
      handle_delivery_estimate(message, session_id, user)
    when "tracking_info"
      handle_tracking_info(message, session_id, user)
    when "cancel_order"
      handle_cancel(message, session_id, user)
    when "cancel_order_check"
      handle_cancel_check(message, session_id)
    when "return_initiate"
      handle_return(message, session_id, user)
    when "return_policy_info"
      handle_return_policy(message, session_id)
    when "login"
      handle_login(message, session_id)
    when "refund_status"
      handle_refund(message, session_id, user)
    when "frustration"
      escalate(message, session_id, user)
    when "unknown"
      ai_reply(
        message,
        "Apologise",
        session_id,

      )
    when "greeting"
      ai_reply(message, "Greet the user warmly and ask how you can help.", session_id)
    else
      ai_reply(
        message,
        "Let the user know you can help with order status, refunds, cancellations, and returns.",
        session_id
      )
    end
  rescue => e
    Rails.logger.error("[DecisionService] Unhandled error: #{e.message}\n#{e.backtrace.first(5).join("\n")}")
    { reply: "Sorry, something went wrong on our end. Please try again in a moment." }
  end

  def self.return_eligible?(order)
  return false unless order.status == "delivered"
  return false if order.return_status == "non_returnable"

  delivered_at = order.respond_to?(:delivered_at) ? order.delivered_at : order.updated_at
  return false unless delivered_at

  (Time.current - delivered_at) <= 7.days
end

def self.refund_eligible?(order)
  return false if order.refund == "non_refundable"

  # Refund allowed only if:
  order.status == "cancelled" ||
  order.return_status == "returned"
end


  # ─────────────────────────────────────────
  # ORDER STATUS
  # ─────────────────────────────────────────
  def self.handle_order_status(message, session_id, user)
    order = fetch_order(message, session_id, user)
    return suggest_recent_orders(message, session_id, user) unless order

    context = <<~TEXT
      Order ##{order.id}
      items: #{order.order_items.map { |item| item.product&.name }.compact.join(", ")}
      Status: #{order.status.humanize}
      Total: ₹#{order.total_amount}
      Track here: https://track.order.com/#{order.id}
    TEXT

    ai_reply(message, context, session_id)
  end

   # ─────────────────────────────────────────
   # LOGIN / ACCOUNT INFO
   # ─────────────────────────────────────────
   def self.handle_login(message, session_id)
  email = extract_email(message)
  password = extract_password(message)

  return {
    reply: "Please provide your email and password to continue."
  } unless email && password

  user = User.find_by(email: email)

  if user && user.authenticate(password)
    MemoryService.set_context(
      session_id: session_id,
      key: "user_email",
      value: user.email
    )

    {
      reply: "You're successfully logged in. How can I help you?"
    }
  else
    {
      reply: "Invalid email or password. Please try again."
    }
  end
end


  # ─────────────────────────────────────────
  # DELIVERY ESTIMATE
  # ─────────────────────────────────────────
  def self.handle_delivery_estimate(message, session_id, user)
    order = fetch_order(message, session_id, user)
    return suggest_recent_orders(message, session_id, user) unless order

    context = "Order ##{order.id} is expected to be delivered within 3–5 business days from the dispatch date."
    ai_reply(message, context, session_id)
  end

  # ─────────────────────────────────────────
  # TRACKING
  # ─────────────────────────────────────────
  def self.handle_tracking_info(message, session_id, user)
    order = fetch_order(message, session_id, user)
    return suggest_recent_orders(message, session_id, user) unless order

    context = "You can track Order ##{order.id} here: https://track.order.com/#{order.id}"
    ai_reply(message, context, session_id)
  end

  # ─────────────────────────────────────────
  # CANCEL ORDER
  # ─────────────────────────────────────────
  def self.handle_cancel(message, session_id, user)
    order = fetch_order(message, session_id, user)
    return suggest_recent_orders(message, session_id, user, intent: "cancel_order") unless order

    if [ "pending", "placed", "processing" ].include?(order.status)
      order.update!(
        status: "cancelled",
        refund: order.refund == "non_refundable" ? "non_refundable" : "refund_initiated"
      )

      OrderMailer.order_cancelled(order).deliver_later
      OrderMailer.refund_initiated(order).deliver_later unless order.refund == "non_refundable"

      return ai_reply(
        message,
        "Order ##{order.id} cancelled successfully. Refund will be processed in 3–5 business days.",
        session_id
      )
    end

    ai_reply(
      message,
      "Order ##{order.id} is already #{order.status.humanize} and cannot be cancelled. You can request a return after delivery.",
      session_id
    )
  end

def self.mark_as_returned(order)
  order.update!(return_status: "returned")

  if order.refund != "non_refundable"
    order.update!(refund: "refund_initiated")
    OrderMailer.refund_initiated(order).deliver_later
  end
end
  # ─────────────────────────────────────────
  # CANCEL POLICY CHECK
  # ─────────────────────────────────────────
  def self.handle_cancel_check(message, session_id)
    ai_reply(
      message,
      "Orders can only be cancelled while they are still in 'pending' status — i.e. before they have been shipped.",
      session_id
    )
  end

  # ─────────────────────────────────────────
  # RETURN INITIATE
  # ─────────────────────────────────────────
  def self.handle_return(message, session_id, user)
  order = fetch_order(message, session_id, user)
  return suggest_recent_orders(message, session_id, user, intent: "return_initiate") unless order

  if order.return_status == "non_returnable"
    return ai_reply(message, "This product is not eligible for return.", session_id)
  end

  unless order.status == "delivered"
    return ai_reply(message, "Return is only allowed after delivery.", session_id)
  end

  unless return_eligible?(order)
    return ai_reply(
      message,
      "Return window (7 days) has expired for Order ##{order.id}.",
      session_id
    )
  end

  if order.return_status == "return_initiated"
    return ai_reply(message, "Return already initiated for Order ##{order.id}.", session_id)
  end

  if order.return_status == "returned"
    return ai_reply(message, "Order ##{order.id} is already returned.", session_id)
  end

  order.update!(return_status: "return_initiated")
  OrderMailer.return_initiated(order).deliver_later

  ai_reply(
    message,
    "Return request created for Order ##{order.id}. Pickup will be scheduled soon.",
    session_id
  )
end

  # ─────────────────────────────────────────
  # RETURN POLICY (RAG-powered)
  # ─────────────────────────────────────────
  def self.handle_return_policy(message, session_id)
    context = RagService.search(message)
    context = "I'm sorry, I couldn't find specific return policy details right now. Please contact support for assistance." if context.blank?

    ai_reply(message, context, session_id)
  end

 # ─────────────────────────────────────────
 # REFUND
 # ─────────────────────────────────────────
 def self.handle_refund(message, session_id, user)
   order = fetch_order(message, session_id, user)
   return suggest_recent_orders(message, session_id, user, intent: "refund_status") unless order

   case order.refund
   when "refunded"
     return ai_reply(message, "Your refund for Order ##{order.id} is already completed.", session_id)

   when "refund_initiated"
     return ai_reply(
       message,
       "Your refund is in process and will complete in 3–5 business days.",
       session_id
     )
   end

   unless refund_eligible?(order)
     return ai_reply(
       message,
       "Refund is not available yet. Complete return first or cancel before shipping.",
       session_id
     )
   end

   order.update!(refund: "refund_initiated")
   OrderMailer.refund_initiated(order).deliver_later

   ai_reply(
     message,
     "Refund initiated for Order ##{order.id}. It will be processed in 3–5 business days.",
     session_id
   )
 end
 # ─────────────────────────────────────────
 # CLARIFICATION
 # ─────────────────────────────────────────
 # ─────────────────────────────────────────
 # ESCALATION (human handoff)
 # ─────────────────────────────────────────
 def self.escalate(message, session_id, user)
  ticket = nil

  begin
    order = fetch_order(message, session_id, user)

    ticket = Tools::TicketTool.create_ticket(
      user: user,
      order: order,
      issue: message
    )

    OrderMailer.ticket_created(ticket).deliver_later
  rescue => e
    Rails.logger.warn("[DecisionService#escalate] #{e.message}")
  end

  context = <<~TEXT
    The user needs human assistance.
    Apologise for the inconvenience.
    Inform them that a support agent will contact them shortly.

    Support Phone: +91-98765-43210
  TEXT

  # optionally include ticket id
  context += "\nYour ticket ID is ##{ticket.id}." if ticket

  {
    reply: ChatService.reply(
      message,
      context,
      session_id: session_id
    ),
    action: "escalate_to_human",
    phone: "+919876543210",
    ticket_id: ticket&.id
  }
end

  # ─────────────────────────────────────────
  # PRIVATE HELPERS
  # ─────────────────────────────────────────

  # Wraps ChatService.reply into the expected { reply: } hash format.
  def self.ai_reply(message, context, session_id)
    { reply: ChatService.reply(message, context, session_id: session_id) }
  end

  # Returns a friendly prompt asking for an order ID.
  def self.ask_for_order_id(message, session_id)
    ai_reply(
      message,
      "I couldn't find an order linked to your account or message. Could you please share your Order ID so I can look into this for you?",
      session_id
    )
  end

 def self.suggest_recent_orders(message, session_id, user, intent: nil)
  return ask_for_order_id(message, session_id) if user.nil?

  orders = Tools::OrderTool.recent_orders(user)
  return ask_for_order_id(message, session_id) if orders.blank?

  # Filter orders based on intent eligibility
  filtered_orders = case intent
  when "cancel_order"
                      orders.select { |o| [ "pending", "placed", "processing" ].include?(o.status) }
  when "return_initiate"
                      orders.select { |o| return_eligible?(o) }
  when "refund_status"
                      orders.select { |o| refund_eligible?(o) }
  else
                      orders
  end

  if filtered_orders.blank?
    return intent ? ai_reply(message, "I couldn't find any orders eligible for this action.", session_id) : ask_for_order_id(message, session_id)
  end

  # Custom prompt text based on intent
  prompt_text = case intent
  when "cancel_order"
                  "Here are your orders eligible for cancellation:"
  when "return_initiate"
                  "Here are your orders eligible for return:"
  when "refund_status"
                  "Here are your orders eligible for a refund status check:"
  else
                  "Here are your recent orders. Please select one:"
  end

  buttons = filtered_orders.map do |o|
    products = o.order_items.map { |item| item.product&.name }.compact.join(", ")

    {
      label: "Order ##{o.id} (₹#{o.total_amount})",
      value: o.id,
      description: products.truncate(40)
    }
  end

  {
    type: "quick_replies",
    text: prompt_text,
    options: buttons
  }
end

  # Resolves an Order from:
  #   1. An order ID mentioned in the message
  #   2. "last/recent/latest" keyword → user's most recent order
  #   3. Last order ID stored in session memory
  #
  # Also caches the resolved order ID in session memory for follow-up messages.
  def self.fetch_order(message, session_id, user)
    # 1️⃣ Explicit order ID in message (e.g. "order 12345" or just "12345")
    order_id = extract_order_id(message)
    if order_id
      order = Tools::OrderTool.find_order(order_id)
      cache_order_id(session_id, order.id) if order
      return order
    end

    # 2️⃣ User is referring to their most recent order
    if message.downcase.match?(/\b(last|recent|latest)\b/)
      order = user ? Tools::OrderTool.latest_order(user) : nil
      cache_order_id(session_id, order.id) if order
      return order
    end

    # 3️⃣ Fall back to last remembered order in this session
    last_id = MemoryService.get_context(session_id: session_id, key: "last_order_id")
    return Tools::OrderTool.find_order(last_id) if last_id

    nil
  end

  # Stores order ID in session memory so subsequent messages don't need to re-supply it.
  def self.cache_order_id(session_id, order_id)
    MemoryService.set_context(session_id: session_id, key: "last_order_id", value: order_id)
  end

  def self.require_login
    {
      reply: "Please provide your registered email or phone number to continue."
    }
  end

  # Extracts the first numeric sequence from a message as a potential order ID.
  # Returns Integer or nil.
  def self.extract_order_id(message)
   # Prefer patterns like "order 1234" / "#1234" over standalone numbers
   match =
  message.match(/(?:order(?:\s*(?:id|number))?[\s#:]*)(\d+)/i) ||
  message.match(/(\d+)/) ||
  message.match(/\b(\d{4,})\b/)

match ? match[1].to_i : nil
  end
end
