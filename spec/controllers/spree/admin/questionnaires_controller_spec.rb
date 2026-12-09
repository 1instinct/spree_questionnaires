require 'spec_helper'

RSpec.describe Spree::Admin::QuestionnairesController, type: :controller do
  routes { Spree::Core::Engine.routes }
  render_views

  let(:admin) do
    Spree::LegacyUser.create!.tap { |user| user.spree_roles << Spree::Role.find_or_create_by!(name: 'admin') }
  end
  let(:plain_user) { Spree::LegacyUser.create! }

  def spree
    Spree::Core::Engine.routes.url_helpers
  end

  def sign_in(user)
    allow(controller).to receive(:try_spree_current_user).and_return(user)
  end

  def answer!(questionnaire, key = 'a', subject = 's1')
    question = questionnaire.questions.first
    Spree::QuestionAnswer.create!(questionnaire: questionnaire, question: question, subject_key: subject,
                                  option_keys: [key], answered_at: Time.current)
  end

  context 'as a non-admin user' do
    before { sign_in(plain_user) }

    it 'is forbidden from index, create and activate' do
      qn = build_questionnaire(status: 'draft')
      get :index
      expect(response).to redirect_to(spree.admin_forbidden_path)
      post :create, params: { questionnaire: { key: 'x', name: 'X' } }
      expect(response).to redirect_to(spree.admin_forbidden_path)
      expect(Spree::Questionnaire.where(key: 'x')).to be_empty
      post :activate, params: { id: qn.id }
      expect(response).to redirect_to(spree.admin_forbidden_path)
      expect(qn.reload.status).to eq 'draft'
    end
  end

  context 'as an admin' do
    before { sign_in(admin) }

    let(:params) do
      { questionnaire: {
        key: 'role', name: 'Role', surface: 'app', position: '1',
        reward: { kind: 'confetti', title: 'Thanks', message: 'Done', haptic: '1', duration_ms: '3000' },
        questions_attributes: {
          '0' => { prompt: 'Which?', kind: 'single', position: '0', options_attributes: {
            '0' => { key: 'a', label: 'A', tags_text: 'tag_a, tag_a2', position: '0' },
            '1' => { key: 'b', label: 'B', tags_text: 'tag_b', position: '1' },
            '2' => { key: '', label: '', tags_text: '', position: '2' }
          } },
          '1' => { prompt: '', kind: 'single', position: '1' }
        }
      } }
    end

    it 'lists questionnaires' do
      build_questionnaire
      get :index
      expect(response.body).to include('role', 'active', 'both')
    end

    it 'creates a draft with nested questions and options, ignoring blank rows' do
      params[:questionnaire][:status] = 'active'
      post :create, params: params
      qn = Spree::Questionnaire.find_by!(key: 'role')
      expect(qn.status).to eq 'draft'
      expect(qn.reward).to eq('kind' => 'confetti', 'title' => 'Thanks', 'message' => 'Done', 'haptic' => true, 'duration_ms' => 3000)
      expect(qn.questions.size).to eq 1
      expect(qn.questions.first.options.map { |o| [o.key, o.tags] }).to eq [['a', %w[tag_a tag_a2]], ['b', ['tag_b']]]
      expect(response).to redirect_to(spree.admin_questionnaire_path(qn))
    end

    it 're-renders with the error for an invalid reward' do
      params[:questionnaire][:reward][:duration_ms] = '9000'
      post :create, params: params
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('duration_ms')
      expect(Spree::Questionnaire.where(key: 'role')).to be_empty
    end

    it 're-renders with the error for an invalid tag' do
      params[:questionnaire][:questions_attributes]['0'][:options_attributes]['0'][:tags_text] = 'Bad Tag'
      post :create, params: params
      expect(response.body).to include('tags')
      expect(Spree::Questionnaire.where(key: 'role')).to be_empty
    end

    it 'renders the new and edit forms' do
      get :new
      expect(response.body).to include('questionnaire[name]', 'questionnaire[reward][kind]',
                                       'questionnaire[questions_attributes][0][prompt]',
                                       'questionnaire[questions_attributes][0][options_attributes][0][tags_text]')
      get :edit, params: { id: build_questionnaire.id }
      expect(response).to have_http_status(:ok)
    end

    it 'ignores a key change on update' do
      qn = build_questionnaire(status: 'draft')
      put :update, params: { id: qn.id, questionnaire: { key: 'renamed', name: 'Renamed' } }
      expect([qn.reload.key, qn.name]).to eq %w[role Renamed]
    end

    describe 'editing once answers exist' do
      let(:qn) { build_questionnaire }
      let(:question) { qn.questions.first }
      let(:option_a) { question.options.first }
      let(:option_b) { question.options.second }

      before { answer!(qn) }

      def update_options(options)
        put :update, params: { id: qn.id, questionnaire: { questions_attributes: {
          '0' => { id: question.id, options_attributes: options }
        } } }
      end

      it 'rejects re-keying an option' do
        update_options('0' => { id: option_a.id, key: 'renamed' })
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('option keys cannot be changed')
        expect(option_a.reload.key).to eq 'a'
      end

      it 'rejects removing an option' do
        update_options('0' => { id: option_b.id, _destroy: '1' })
        expect(response.body).to include('options cannot be removed')
        expect(Spree::QuestionOption.exists?(option_b.id)).to be true
      end

      it 'rejects removing a question' do
        put :update, params: { id: qn.id, questionnaire: { questions_attributes: { '0' => { id: question.id, _destroy: '1' } } } }
        expect(response.body).to include('cannot be removed')
        expect(Spree::Question.exists?(question.id)).to be true
      end

      it 'still allows label and tag edits and new options' do
        update_options('0' => { id: option_a.id, label: 'Alpha', tags_text: 'newtag' },
                       '1' => { key: 'c', label: 'C', tags_text: 'tag_c', position: '2' })
        expect(option_a.reload.label).to eq 'Alpha'
        expect(option_a.tags).to eq ['newtag']
        expect(question.reload.options.map(&:key)).to eq %w[a b c]
      end

      it 'offers neither key editing nor removal in the edit form' do
        get :edit, params: { id: qn.id }
        expect(response.body).not_to include('[options_attributes][0][_destroy]')
        expect(response.body).to match(/name="questionnaire\[questions_attributes\]\[0\]\[options_attributes\]\[0\]\[key\]"[^>]*disabled|disabled[^>]*name="questionnaire\[questions_attributes\]\[0\]\[options_attributes\]\[0\]\[key\]"/)
      end

      it 'refuses to delete a questionnaire that has answers' do
        delete :destroy, params: { id: qn.id }
        expect(Spree::Questionnaire.exists?(qn.id)).to be true
      end
    end

    describe 'activate and archive' do
      it 'activates a draft with questions and options, then archives it' do
        qn = build_questionnaire(status: 'draft')
        post :activate, params: { id: qn.id }
        expect(qn.reload.status).to eq 'active'
        expect(response).to redirect_to(spree.admin_questionnaire_path(qn))
        post :archive, params: { id: qn.id }
        expect(qn.reload.status).to eq 'archived'
      end

      it 'refuses to activate with no questions' do
        qn = Spree::Questionnaire.create!(key: 'empty', name: 'Empty')
        post :activate, params: { id: qn.id }
        expect(qn.reload.status).to eq 'draft'
        expect(flash[:error]).to include('at least one question')
      end

      it 'refuses to activate when a question has no options' do
        qn = Spree::Questionnaire.create!(key: 'noopts', name: 'N', questions_attributes: [{ prompt: 'p' }])
        post :activate, params: { id: qn.id }
        expect(qn.reload.status).to eq 'draft'
        expect(flash[:error]).to include('without options')
      end

      it 'refuses to activate an already active questionnaire' do
        qn = build_questionnaire
        post :activate, params: { id: qn.id }
        expect(flash[:error]).to include('Cannot activate')
      end
    end

    describe 'GET show' do
      it 'lists per-option answer counts' do
        qn = build_questionnaire(questions: [{ prompt: 'Pick', kind: 'multi', options: [
          { key: 'a', label: 'Alpha', tags: ['ta'] }, { key: 'b', label: 'Beta', tags: [] }
        ] }])
        question = qn.questions.first
        { 's1' => %w[a], 's2' => %w[a b], 's3' => %w[a] }.each do |subject, keys|
          Spree::QuestionAnswer.create!(questionnaire: qn, question: question, subject_key: subject,
                                        option_keys: keys, answered_at: Time.current)
        end
        get :show, params: { id: qn.id }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('Pick', '3 answers', 'Activate', 'Archive')
        expect(response.body).to match(/Alpha.*?<td>3<\/td>/m)
        expect(response.body).to match(/Beta.*?<td>1<\/td>/m)
      end

      it 'shows zero counts with no answers' do
        get :show, params: { id: build_questionnaire.id }
        expect(response.body).to include('0 answers')
      end
    end
  end

  it 'adds the sidebar menu entry' do
    expect(Deface::Override.all.values.flat_map(&:values).map(&:name)).to include('add_questionnaires_menu')
  end
end
