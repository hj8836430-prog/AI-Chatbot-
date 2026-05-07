class ChatService
  def self.reply(message, context, session_id:)
    history = MemoryService.history(session_id: session_id)

    prompt = <<~PROMPT
      You are a friendly and professional e-commerce customer support agent.

      Guidelines:
      - Be warm, concise, and natural — never robotic or formal.
      - Base your reply ONLY on the provided Context. Do NOT invent extra information only reply the context in proper manner follow it strictly.
      - and don't ask the further questions only reply that's it
      - If context is insufficient, politely ask the user for more details.
      - Keep responses short (2–3 sentences) unless detail is truly needed.
      - Mirror the user's language/tone where appropriate.
      - For greetings, respond warmly and ask how you can help.


      --- Conversation History ---
      #{history.presence || "(No prior conversation)"}

      --- Context ---
      #{context.presence || "(No specific context provided)"}

      --- Current Message ---
      User: #{message}
      Assistant:
    PROMPT

    Rails.logger.info("[ChatService] history:\n#{history.presence || '(No prior conversation)'}")

    response = LLM.complete(prompt: prompt)
    response.completion.strip
  end
end
