class MemoryService
  # Last N turns always sent verbatim to the LLM.
  RECENT_TURNS  = 6

  # Once a session exceeds this many turns, older ones get summarised.
  SUMMARY_AFTER = 20

  # Redis TTL for cached summaries (24 hours).
  SUMMARY_TTL = 86_400

  # ──────────────────────────────────────────────────────────────────────
  # WRITE
  # ──────────────────────────────────────────────────────────────────────

  # Persist one conversation turn.
  #
  # @param session_id [String]
  # @param role       [String]  "user" | "assistant" | "system"
  # @param message    [String]
  def self.add(session_id:, role:, message:)
    message = message.to_s

    if message.blank?
      Rails.logger.warn("[MemoryService] Skipping blank message — role=#{role} session=#{session_id}")
      return
    end

    Conversation.create!(session_id: session_id, role: role, message: message)
  end

  # ──────────────────────────────────────────────────────────────────────
  # READ — hybrid history for LLM prompts
  # ──────────────────────────────────────────────────────────────────────

  # Returns visible messages for a session in a format suitable for UI.
  #
  # @return [Array<Hash>] list of { sender: "user"|"bot", text: "..." }
  def self.get_visible_turns(session_id)
    visible_turns(session_id).map do |c|
      {
        sender: c.role == "assistant" ? "bot" : "user",
        text: c.message
      }
    end
  end

  # Returns a prompt-ready string of conversation history.
  #
  # Short sessions  (≤ SUMMARY_AFTER turns) → all turns verbatim.
  # Long sessions   (>  SUMMARY_AFTER turns) → AI summary of older turns
  #                                            + last RECENT_TURNS verbatim.
  #
  # System ctx: rows (ctx:key=value) are always excluded from visible history.
  #
  # @return [String]
  def self.history(session_id:)
    turns = visible_turns(session_id)
    total = turns.size

    if total <= SUMMARY_AFTER
      # Short session — send everything verbatim
      format_turns(turns)
    else
      # Long session — summarise old part, keep recent verbatim
      recent = turns.last(RECENT_TURNS)
      old    = turns.first(total - RECENT_TURNS)

      summary_text = cached_summary(session_id, old)
      recent_text  = format_turns(recent)

      "[Earlier conversation summary]\n#{summary_text}\n\n[Recent messages]\n#{recent_text}"
    end
  end

  # ──────────────────────────────────────────────────────────────────────
  # SESSION MANAGEMENT
  # ──────────────────────────────────────────────────────────────────────
  # Clears all conversation turns for a session except for system context.
  #
  # @param session_id [String]
  # @return [Integer] number of deleted records
  def self.clear_conversation(session_id:)
    Conversation
      .where(session_id: session_id)
      .where.not("role = 'system' AND message LIKE 'ctx:user_email%'")
      .delete_all
  end

  # ──────────────────────────────────────────────────────────────────────
  # SESSION CONTEXT  (key-value store inside the conversations table)
  # ──────────────────────────────────────────────────────────────────────
  # Stored as role="system" rows with message "ctx:key=value".
  # These are filtered out of visible history so the LLM never sees them.

  # @param key   [String]
  # @param value [#to_s]
  def self.set_context(session_id:, key:, value:)
  record = Conversation
    .where(session_id: session_id, role: "system")
    .where("message LIKE ?", "ctx:#{key}=%")
    .first

  if record
    record.update!(message: "ctx:#{key}=#{value}")
  else
    Conversation.create!(
      session_id: session_id,
      role: "system",
      message: "ctx:#{key}=#{value}"
    )
  end
end

  # @return [String, nil]
  def self.get_context(session_id:, key:)
    record = Conversation
      .where(session_id: session_id, role: "system")
      .where("message LIKE ?", "ctx:#{key}=%")
      .order(created_at: :desc)
      .first

    return nil unless record

    # "ctx:last_order_id=42"  →  "42"
    # split limit of 2 ensures values containing "=" (e.g. URLs) are preserved
    record.message.split("=", 2).last
  end

  # ──────────────────────────────────────────────────────────────────────
  # PRIVATE
  # ──────────────────────────────────────────────────────────────────────
  private

  # All non-context conversation rows for this session, oldest first.
  def self.visible_turns(session_id)
    Conversation
      .where(session_id: session_id)
      .where.not("role = 'system' AND message LIKE 'ctx:%'")
      .order(created_at: :asc)
      .to_a
  end

  # Formats an array of Conversation records into "role: message" lines.
  def self.format_turns(turns)
    turns.map { |c| "#{c.role}: #{c.message}" }.join("\n")
  end

  # Returns a cached AI summary of the given (older) turns.
  # Cache key includes the ID of the last old turn so the summary is
  # automatically invalidated when new turns are added.
  def self.cached_summary(session_id, old_turns)
    cache_key = "memsummary:#{session_id}:#{old_turns.last.id}"

    cached = begin
      $redis.get(cache_key)
    rescue => e
      Rails.logger.warn("[MemoryService] Redis read failed: #{e.message}")
      nil
    end

    return cached if cached.present?

    # Generate summary via LLM
    text = format_turns(old_turns)

    prompt = <<~PROMPT
      Summarize the following customer support conversation.
      Keep any order IDs, issue types, and resolution status mentioned.
      Be factual and concise — 2 to 3 sentences maximum.

      #{text}
    PROMPT

    result = LLM.complete(prompt: prompt).completion.strip

    begin
      $redis.setex(cache_key, SUMMARY_TTL, result)
    rescue => e
      Rails.logger.warn("[MemoryService] Redis write failed: #{e.message}")
    end

    result
  end
end
