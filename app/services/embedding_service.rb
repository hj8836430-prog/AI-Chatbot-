# app/services/embedding_service.rb
require "digest"
require "json"
require "httparty"

class EmbeddingService
  OLLAMA_URL = ENV.fetch("OLLAMA_URL", "http://localhost:11434/api/embeddings").freeze
  MODEL      = ENV.fetch("OLLAMA_EMBED_MODEL", "nomic-embed-text").freeze

  # Redis TTL for cached embeddings: 7 days (embeddings are deterministic).
  CACHE_TTL = 7 * 24 * 3600

  # Generate a vector embedding for the given text.
  # Returns Array<Float> or [] on error.
  def self.generate(text)
    return [] if text.blank?

    # Normalise whitespace so cache hits are maximised
    normalized = text.strip.gsub(/\s+/, " ")
    key = cache_key(normalized)

    # 1️⃣ Redis cache
    cached = $redis.get(key)
    if cached
      begin
        return JSON.parse(cached)
      rescue JSON::ParserError
        $redis.del(key)   # stale / corrupt entry – delete and re-fetch
      end
    end

    # 2️⃣ Fetch from Ollama
    embedding = fetch_embedding(normalized)
    return [] if embedding.empty?

    # 3️⃣ Store in Redis with TTL
    $redis.setex(key, CACHE_TTL, embedding.to_json)

    embedding
  end

  # ──────────────────────────────────
  private
  # ──────────────────────────────────

  def self.fetch_embedding(text)
    response = HTTParty.post(
      OLLAMA_URL,
      headers: { "Content-Type" => "application/json" },
      body: { model: MODEL, prompt: text }.to_json,
      timeout: 15
    )

    unless response.success?
      Rails.logger.error("[EmbeddingService] Ollama HTTP #{response.code}: #{response.body}")
      return []
    end

    parsed = JSON.parse(response.body)
    embedding = parsed["embedding"]

    if embedding.blank? || !embedding.is_a?(Array)
      Rails.logger.error("[EmbeddingService] Unexpected Ollama response shape: #{parsed.inspect}")
      return []
    end

    embedding
  rescue Net::ReadTimeout, Net::OpenTimeout => e
    Rails.logger.error("[EmbeddingService] Ollama timeout: #{e.message}")
    []
  rescue => e
    Rails.logger.error("[EmbeddingService] Unexpected error: #{e.message}")
    []
  end

  def self.cache_key(text)
    "emb:#{MODEL}:#{Digest::SHA256.hexdigest(text)}"
  end
end
