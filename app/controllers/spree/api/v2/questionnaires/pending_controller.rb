module Spree
  module Api
    module V2
      module Questionnaires
        class PendingController < Spree::Api::V2::Experiments::BaseController
          def index
            surface = params[:surface].to_s
            unless SpreeQuestionnaires::Pending::SURFACES.include?(surface)
              return render_error_payload("unknown surface #{surface.inspect}", 400)
            end

            question = SpreeQuestionnaires::Pending.call(
              subject_key: subject_key, surface: surface,
              attrs: params.permit(:platform, :app_version, :locale).to_h
            )
            return head :no_content unless question

            render json: {
              id: question.id, prompt: question.prompt, kind: question.kind,
              options: question.options.map { |option| { key: option.key, label: option.label } },
              reward: question.questionnaire.reward
            }
          end
        end
      end
    end
  end
end
