class ChatController < ApplicationController
  protect_from_forgery with: :null_session

  def create
    message = params[:message]
    session_id = params[:session_id]

    Rails.logger.info("[ChatController] Received message: #{message} (session: #{session_id})")

    MemoryService.add(session_id: session_id, role: "user", message: message)

    # -------------------------------
    # Identity Validation
    # -------------------------------
    identity_result = ValidationService.validate_identity(message)

    if identity_result[:status] == :success
      key = identity_result[:type] == :email ? "user_email" : "user_phone"
      MemoryService.set_context(session_id: session_id, key: key, value: identity_result[:value])

    elsif [ :invalid_format, :not_found ].include?(identity_result[:status])
      reply = identity_result[:message]

      MemoryService.add(session_id: session_id, role: "assistant", message: reply)

      return render json: base_response(
        intent: "identification",
        result: text_response(reply)
      )
    end

    # -------------------------------
    # Intent Detection
    # -------------------------------
    intent = IntentService.detect(message, session_id: session_id)

    # -------------------------------
    # Decision Layer
    # -------------------------------
    result =
      if intent == "greeting"
        text_response(ChatService.reply(message, "", session_id: session_id))
      else
        user = find_user_from_session(session_id)

        DecisionService.handle(
          intent,
          message,
          session_id: session_id,
          user: user
        )
      end

    # -------------------------------
    # Memory Storage (IMPORTANT)
    # -------------------------------
    store_assistant_message(session_id, result)

    # -------------------------------
    # Final Response
    # -------------------------------
    render json: base_response(intent: intent, result: result)
  end

  def history
    session_id = params[:session_id]
    return render json: { messages: [] }, status: :bad_request if session_id.blank?

    messages = MemoryService.get_visible_turns(session_id)
    render json: { messages: messages }
  end

  def clear
    session_id = params[:session_id]
    return render json: { error: "Session ID required" }, status: :bad_request if session_id.blank?

    deleted_count = MemoryService.clear_conversation(session_id: session_id)
    render json: { status: "success", deleted: deleted_count }
  end

  private

  # -------------------------------
  # Helpers
  # -------------------------------

  def find_user_from_session(session_id)
    email = MemoryService.get_context(session_id: session_id, key: "user_email")
    return nil unless email

    User.find_by(email: email)
  end

  def text_response(text)
    {
      type: "text",
      reply: text
    }
  end

  def quick_reply_response(text, options)
    {
      type: "quick_replies",
      text: text,
      options: options,
      reply: nil
    }
  end

  def store_assistant_message(session_id, result)
    if result[:type] == "quick_replies"
      MemoryService.add(
        session_id: session_id,
        role: "assistant",
        message: result[:text]
      )
    else
      MemoryService.add(
        session_id: session_id,
        role: "assistant",
        message: result[:reply]
      )
    end
  end

  def base_response(intent:, result:)
    {
      intent: intent,
      type: result[:type],
      reply: result[:reply],
      text: result[:text],
      options: result[:options],
      action: result[:action],
      phone: result[:phone],
      ticket_id: result[:ticket_id]
    }
  end
end
