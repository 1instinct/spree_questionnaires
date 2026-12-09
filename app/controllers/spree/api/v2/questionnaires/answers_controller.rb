module Spree
  module Api
    module V2
      module Questionnaires
        class AnswersController < Spree::Api::V2::Experiments::BaseController
          def create
            question = Spree::Question.joins(:questionnaire)
                                      .where(spree_questionnaires: { status: 'active' })
                                      .includes(:options, :questionnaire).find_by(id: params[:question_id])
            return render_error_payload('question not found', 404) unless question

            option_keys = params[:option_keys]
            option_keys = option_keys.to_a if option_keys.is_a?(ActionController::Parameters)
            SpreeQuestionnaires::Answerer.call(question: question, subject_key: subject_key, option_keys: option_keys)
            render json: { ok: true, reward: question.questionnaire.reward }
          rescue SpreeQuestionnaires::Answerer::AlreadyAnswered => e
            render_error_payload(e.message, 409)
          rescue SpreeQuestionnaires::Answerer::Invalid => e
            render_error_payload(e.message, 422)
          end
        end
      end
    end
  end
end
