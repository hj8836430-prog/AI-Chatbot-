class DocumentLoader
  POLICY_FILE = Rails.root.join("app/lib/data/policies.txt").freeze

  # Chunk size in characters. 500 chars ≈ ~80–100 words, good for RAG retrieval.
  CHUNK_SIZE = 500

  # Overlap between consecutive chunks (in characters) so context is not lost
  # at chunk boundaries.
  OVERLAP = 50

  # Loads and chunks the policy document.
  # Returns an Array of non-empty String chunks.
  def self.load
    unless File.exist?(POLICY_FILE)
      Rails.logger.error("[DocumentLoader] Policy file not found at: #{POLICY_FILE}")
      return []
    end

    text = File.read(POLICY_FILE, encoding: "UTF-8").strip
    return [] if text.empty?

    chunk(text)
  end

  private

  # Splits text into overlapping fixed-size chunks so that sentence/paragraph
  # context is not abruptly cut off at boundaries.
  def self.chunk(text)
    chunks = []
    start = 0

    while start < text.length
      slice = text[start, CHUNK_SIZE]
      chunks << slice.strip unless slice.strip.empty?
      start += CHUNK_SIZE - OVERLAP   # advance with overlap
    end

    chunks
  end
end
