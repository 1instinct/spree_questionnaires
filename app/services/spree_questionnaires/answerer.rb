module SpreeQuestionnaires
  # Stores one answer and writes the chosen options' tags on the subject key.
  # Tags come only from QuestionOption#tags, never from the caller.
  module Answerer
    class Error < StandardError; end
    class AlreadyAnswered < Error; end
    class Invalid < Error; end

    module_function

    # Returns the Spree::QuestionAnswer. Raises AlreadyAnswered or Invalid, storing nothing.
    def call(question:, subject_key:, option_keys:)
      keys = validated_keys(question, option_keys)
      options = question.options.select { |option| keys.include?(option.key) }

      Spree::QuestionAnswer.transaction do
        # The unique index on [question_id, subject_key] decides a double submit:
        # the loser raises RecordNotUnique before any tag is written.
        answer = Spree::QuestionAnswer.create!(
          questionnaire_id: question.questionnaire_id, question_id: question.id, subject_key: subject_key,
          option_keys: keys, answered_at: Time.current
        )
        write_tags(subject_key, options.flat_map(&:tags).uniq)
        answer
      end
    rescue ActiveRecord::RecordNotUnique
      raise AlreadyAnswered, 'question already answered'
    rescue ActiveRecord::RecordInvalid => e
      raise AlreadyAnswered, 'question already answered' if e.record.errors.of_kind?(:subject_key, :taken)

      raise
    end

    def validated_keys(question, option_keys)
      unless option_keys.is_a?(Array) && option_keys.all? { |key| key.is_a?(String) }
        raise Invalid, 'option_keys must be a list of strings'
      end

      raise Invalid, 'choose at least one option' if option_keys.empty?
      raise Invalid, 'option_keys must not repeat' if option_keys.uniq.size != option_keys.size
      raise Invalid, 'choose exactly one option' if question.kind == 'single' && option_keys.size > 1

      unknown = option_keys - question.options.map(&:key)
      raise Invalid, 'unknown option for this question' if unknown.any?

      option_keys
    end

    def write_tags(subject_key, tags)
      return if tags.empty?

      now = Time.current
      rows = tags.map { |tag| { subject_key: subject_key, tag: tag, created_at: now, updated_at: now } }
      Spree::SubjectTag.insert_all(rows, unique_by: %i[subject_key tag])
    end
  end
end
