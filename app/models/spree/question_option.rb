module Spree
  class QuestionOption < Spree::Base
    FORMAT = /\A[a-z][a-z0-9_]*\z/.freeze
    MAX_TAGS = 10

    belongs_to :question, class_name: 'Spree::Question', inverse_of: :options

    validates :key, presence: true, format: { with: FORMAT }, uniqueness: { scope: :question_id }
    validates :label, presence: true, length: { maximum: 200 }
    validate :tags_are_valid

    # Comma-separated form field for the tags array.
    def tags_text
      Array(tags).join(', ')
    end

    def tags_text=(text)
      self.tags = text.to_s.split(',').map(&:strip).reject(&:blank?).uniq
    end

    private

    def tags_are_valid
      unless tags.is_a?(Array) && tags.all? { |tag| tag.is_a?(String) && FORMAT.match?(tag) }
        return errors.add(:tags, 'must be a list of lowercase tag names (letters, digits, underscores)')
      end

      errors.add(:tags, "can have at most #{MAX_TAGS}") if tags.size > MAX_TAGS
    end
  end
end
