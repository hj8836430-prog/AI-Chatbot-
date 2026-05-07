# app/services/intent_service.rb
#
# Two-stage intent detection:
#   1. Rule-based fast-path (frustration, simple greetings)
#   2. Semantic similarity against pre-computed phrase embeddings
#   3. AI fallback via LLM prompt if semantic score is too low

class IntentService
  include IntentData

  # Minimum cosine-similarity score to accept a semantic match.
  SEMANTIC_THRESHOLD = 0.75

  # ──────────────────────────────────────────────────────────
  # Public API
  # ──────────────────────────────────────────────────────────

  # Detect the intent of a user message given session context.
  #
  # @param message    [String]
  # @param session_id [String]
  # @return           [String]  one of the INTENT_DATA keys, "frustration", or "unknown"
  def self.detect(message, session_id:)
    history = MemoryService.history(session_id: session_id)
    combined_text = "#{history}\n#{message}".strip

    # Stage 1 — fast rule-based checks
    return "frustration" if frustration?(combined_text)
    return "greeting"    if greeting_only?(message)

    # Stage 2 — semantic similarity
    intent = semantic_intent(combined_text)
    return intent if intent && intent != "unknown"

    # Stage 3 — LLM fallback
    ai_detect(message, history)
  end

  # ──────────────────────────────────────────────────────────
  # Pre-compute embeddings at boot (call from an initializer)
  # ──────────────────────────────────────────────────────────

  # Returns { intent_name => [embedding_vectors] }
  # Result is memoized so embeddings are only fetched once per process.
  def self.intent_embeddings
    @intent_embeddings ||= begin
      Rails.logger.info("[IntentService] Pre-computing intent embeddings…")
      IntentData::INTENT_DATA.transform_values do |phrases|
        phrases.filter_map do |phrase|
          vec = EmbeddingService.generate(phrase)
          vec.present? ? vec : nil
        end
      end
    end
  end

  # ──────────────────────────────────────────────────────────
  # Private
  # ──────────────────────────────────────────────────────────
  private

  # ── Rule-based fast paths ──────────────────────────────────

  FRUSTRATION_PATTERN = /\b(worst|bad service|angry|frustrated|terrible|useless|bura|gussa)\b/i.freeze
  GREETING_PATTERN    = /\A\s*(hi+|hello+|hey+|good\s+(morning|afternoon|evening)|namaste|howdy)\W*\z/i.freeze

  def self.frustration?(text)
    text.match?(FRUSTRATION_PATTERN)
  end

  def self.greeting_only?(message)
    message.strip.match?(GREETING_PATTERN)
  end

  # ── Semantic intent (cosine similarity) ───────────────────

  def self.semantic_intent(text)
    query_vec = EmbeddingService.generate(text)
    return "unknown" if query_vec.blank?

    best_intent = "unknown"
    best_score  = -Float::INFINITY

    intent_embeddings.each do |intent, phrase_vecs|
      phrase_vecs.each do |phrase_vec|
        score = cosine_similarity(query_vec, phrase_vec)
        if score > best_score
          best_score  = score
          best_intent = intent.to_s
        end
      end
    end

    best_score >= SEMANTIC_THRESHOLD ? best_intent : "unknown"
  end

  def self.cosine_similarity(a, b)
    return 0.0 if a.empty? || b.empty? || a.length != b.length

    dot   = a.zip(b).sum { |x, y| x * y }
    mag_a = Math.sqrt(a.sum { |x| x**2 })
    mag_b = Math.sqrt(b.sum { |x| x**2 })

    return 0.0 if mag_a.zero? || mag_b.zero?

    (dot / (mag_a * mag_b)).clamp(-1.0, 1.0)
  end

  # ── LLM fallback ──────────────────────────────────────────

  def self.ai_detect(message, history)
    intent_list = IntentData::INTENT_DATA.keys.map(&:to_s).concat(%w[frustration greeting unknown])

    # Create a mapping of intent to a brief description to help the LLM
    descriptions = {
      "order_status" => "User wants to know where their order is or its current state",
      "delivery_estimate" => "User is asking when their order will arrive",
      "tracking_info" => "User wants a tracking number or link",
      "cancel_order" => "User wants to cancel an order they just placed",
      "cancel_order_check" => "User is asking if cancellation is possible or about the policy",
      "return_initiate" => "User wants to start a return process or reports a defective product",
      "return_policy_info" => "User is asking about the rules/window for returns",
      "refund_status" => "User is asking about the status of their money/refund",
      "frustration" => "User is expressing anger, annoyance, or disappointment",
      "greeting" => "User is saying hello or starting a conversation",
      "login" => "User wants to access their account or log in",
      "unknown" => "The message does not fit any of the above categories"
    }

    intent_descriptions = intent_list.map { |i| "- #{i}: #{descriptions[i] || 'No description available'}" }.join("\n")

    prompt = <<~PROMPT
      You are an expert intent classifier for an e-commerce customer support chatbot.
      Your goal is to analyze the latest user message and categorize it into exactly one intent.

      --- Intent Categories ---
      #{intent_descriptions}

      --- Conversation Context ---
      History:
      #{history.presence || "(none)"}

      Latest User Message: "#{message}"

      --- Instructions ---
      1. Analyze the message in the context of the conversation history.
      2. Select the most appropriate intent label from the list above.
      3. Return ONLY the label (e.g., "order_status") — no punctuation, no explanation.
      4. If the message is ambiguous or doesn't fit any category, return "unknown".

      Intent Label:
    PROMPT

    response = LLM.complete(prompt: prompt)
    clean_intent(response.completion)
  end

  def self.clean_intent(raw)
    allowed = IntentData::INTENT_DATA.keys.map(&:to_s) + %w[frustration greeting unknown]
    text = raw.to_s.downcase.strip
    allowed.find { |label| text.include?(label) } || "unknown"
  end
end
