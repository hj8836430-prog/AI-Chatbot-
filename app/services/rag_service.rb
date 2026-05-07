class RagService
  # Number of top chunks to return.
  TOP_K = 2

  # Minimum similarity score to include a chunk (prevents irrelevant results).
  # Range: 0.0 – 1.0 (cosine similarity). Tune as needed.
  MIN_SCORE = 0.1

  # Retrieve the most relevant policy chunks for the given query.
  #
  # Uses semantic (embedding-based) similarity when embeddings are available,
  # with a keyword-overlap fallback when Ollama is unavailable.
  #
  # @param query  [String]
  # @return       [String]  top-K chunks joined with newlines, or "" if nothing found
  def self.search(query)
    return "" if query.blank?

    chunks = DocumentLoader.load
    return "" if chunks.empty?

    query_embedding = EmbeddingService.generate(query)

    scored = if query_embedding.present?
      semantic_score(query_embedding, chunks)
    else
      keyword_score(query, chunks)
    end

    top = scored
      .select { |c| c[:score] >= MIN_SCORE }
      .sort_by { |c| -c[:score] }
      .first(TOP_K)

   result = top.map { |c| c[:text] }.join("\n\n")

   # Truncate to keep total prompt size safe
   result.truncate(1200, omission: "…")
  end

  private

  # ── Semantic scoring (preferred) ──────────────────────────

  def self.semantic_score(query_embedding, chunks)
    chunks.map do |chunk|
      chunk_embedding = EmbeddingService.generate(chunk)
      score = chunk_embedding.present? ? cosine_similarity(query_embedding, chunk_embedding) : 0.0
      { text: chunk, score: score }
    end
  end

  def self.cosine_similarity(a, b)
    return 0.0 if a.empty? || b.empty? || a.length != b.length

    dot   = a.zip(b).sum { |x, y| x * y }
    mag_a = Math.sqrt(a.sum { |x| x**2 })
    mag_b = Math.sqrt(b.sum { |x| x**2 })

    return 0.0 if mag_a.zero? || mag_b.zero?

    (dot / (mag_a * mag_b)).clamp(-1.0, 1.0)
  end

  # ── Keyword-overlap fallback ───────────────────────────────
  # Simple Jaccard-style word overlap. Works without Ollama.

  def self.keyword_score(query, chunks)
    query_words = tokenize(query)

    chunks.map do |chunk|
      chunk_words = tokenize(chunk)
      overlap     = (query_words & chunk_words).size
      union       = (query_words | chunk_words).size
      score       = union.zero? ? 0.0 : overlap.to_f / union
      { text: chunk, score: score }
    end
  end

  def self.tokenize(text)
    text.downcase.scan(/\w+/) - stopwords
  end

  # Common English + Hindi stopwords to ignore during keyword matching.
  def self.stopwords
    %w[a an the is are was were be been being have has had do does did
       will would could should may might shall can i you he she it we they
       my your his her its our their me him us them this that these those
       and or but if so for of in on at to from with about kya hai mera
       meri mere aap yeh woh]
  end
end
