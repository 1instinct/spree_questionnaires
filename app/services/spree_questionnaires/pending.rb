module SpreeQuestionnaires
  # The next question a subject should be asked, or nil. Never exposes tags.
  module Pending
    SURFACES = %w[app site].freeze

    module_function

    def call(subject_key:, surface:, attrs: {})
      return nil unless SURFACES.include?(surface)

      attributes = (attrs || {}).to_h.stringify_keys
                                .merge('tags' => Spree::SubjectTag.where(subject_key: subject_key).pluck(:tag))
      questionnaires = Spree::Questionnaire.where(status: 'active', surface: [surface, 'both'])
                                           .includes(:audience, questions: :options).order(:position, :id)

      questionnaires.each do |questionnaire|
        next unless SpreeExperiments::AudienceMatcher.match?(questionnaire.audience, attributes)

        questions = questionnaire.questions.to_a
        next if questions.empty? || questions.any? { |q| q.options.empty? }

        answered = Spree::QuestionAnswer.where(subject_key: subject_key, question_id: questions.map(&:id))
                                        .pluck(:question_id)
        question = questions.find { |q| !answered.include?(q.id) }
        return question if question
      end
      nil
    end
  end
end
