require 'spec_helper'

RSpec.describe 'Questionnaires public API', type: :request do
  let(:anon) { 'anon-1' }
  let(:headers) { { 'X-Experiments-Anon-Id' => anon } }
  let(:user) { Spree.user_class.create! }
  let(:other_user) { Spree.user_class.create! }
  let(:application) { Doorkeeper::Application.create!(name: 'test', redirect_uri: 'urn:ietf:wg:oauth:2.0:oob') }

  def auth_for(person, base = headers)
    token = Doorkeeper::AccessToken.create!(application: application, resource_owner_id: person.id, expires_in: 3600)
    base.merge('Authorization' => "Bearer #{token.token}")
  end

  def json
    JSON.parse(response.body)
  end

  def get_pending(hdrs = headers, params = { surface: 'app' })
    get '/api/v2/questionnaires/pending', params: params, headers: hdrs
  end

  def post_answer(question_id, keys, hdrs = headers)
    post '/api/v2/questionnaires/answers', params: { question_id: question_id, option_keys: keys }.to_json,
                                           headers: hdrs.merge('CONTENT_TYPE' => 'application/json')
  end

  let!(:questionnaire) { build_questionnaire(reward: { 'kind' => 'confetti', 'title' => 'Thanks', 'duration_ms' => 3000 }) }
  let(:question) { questionnaire.questions.first }

  def tags_for(key)
    Spree::SubjectTag.where(subject_key: key).pluck(:tag).sort
  end

  describe 'anon ID header' do
    it 'returns 400 without or with a malformed ID and stores nothing' do
      expect do
        get_pending({})
        expect(response).to have_http_status(400)
        post_answer(question.id, ['a'], {})
        expect(response).to have_http_status(400)
        ['a' * 65, 'has space', 'user:1'].each do |bad|
          get_pending({ 'X-Experiments-Anon-Id' => bad })
          expect(response).to have_http_status(400)
          post_answer(question.id, ['a'], { 'X-Experiments-Anon-Id' => bad })
          expect(response).to have_http_status(400)
        end
      end.not_to(change { [Spree::QuestionAnswer.count, Spree::SubjectTag.count] })
    end
  end

  describe 'GET pending' do
    it 'returns one question with options, reward and no tags' do
      get_pending
      expect(response).to have_http_status(200)
      expect(json).to eq(
        'id' => question.id, 'prompt' => 'Which?', 'kind' => 'single',
        'options' => [{ 'key' => 'a', 'label' => 'A' }, { 'key' => 'b', 'label' => 'B' }],
        'reward' => { 'kind' => 'confetti', 'title' => 'Thanks', 'duration_ms' => 3000 }
      )
      expect(response.body).not_to include('tag_a')
    end

    it 'returns 204 when nothing is pending' do
      questionnaire.update!(status: 'archived')
      get_pending
      expect(response).to have_http_status(204)
      expect(response.body).to be_empty
    end

    it 'returns 204 for the wrong surface and outside the audience' do
      questionnaire.update!(surface: 'site')
      get_pending
      expect(response).to have_http_status(204)
      questionnaire.update!(surface: 'both',
                            audience: Spree::Audience.create!(name: 'ios', rules: [{ 'attribute' => 'platform', 'op' => 'eq', 'value' => 'ios' }]))
      get_pending(headers, surface: 'app', platform: 'android')
      expect(response).to have_http_status(204)
      get_pending(headers, surface: 'app', platform: 'ios')
      expect(response).to have_http_status(200)
    end

    it 'returns 400 for a missing or unknown surface' do
      get_pending(headers, {})
      expect(response).to have_http_status(400)
      get_pending(headers, surface: 'tv')
      expect(response).to have_http_status(400)
    end

    it 'is not returned again after answering' do
      post_answer(question.id, ['a'])
      get_pending
      expect(response).to have_http_status(204)
    end
  end

  describe 'POST answers' do
    it 'stores the answer, writes the option tags and returns the reward' do
      post_answer(question.id, ['a'])
      expect(response).to have_http_status(200)
      expect(json).to eq('ok' => true, 'reward' => { 'kind' => 'confetti', 'title' => 'Thanks', 'duration_ms' => 3000 })
      answer = Spree::QuestionAnswer.find_by!(subject_key: anon)
      expect(answer.option_keys).to eq ['a']
      expect(answer.question).to eq question
      expect(tags_for(anon)).to eq ['tag_a']
    end

    it 'gives 409 on a repeat and leaves tags unchanged' do
      post_answer(question.id, ['a'])
      post_answer(question.id, ['b'])
      expect(response).to have_http_status(409)
      expect(tags_for(anon)).to eq ['tag_a']
      expect(Spree::QuestionAnswer.count).to eq 1
      expect(Spree::QuestionAnswer.first.option_keys).to eq ['a']
    end

    it 'gives 422 and stores nothing for an option of another question' do
      build_questionnaire(key: 'other', questions: [{ prompt: 'x', options: [{ key: 'zzz', label: 'Z', tags: ['zed'] }] }])
      expect do
        post_answer(question.id, ['zzz'])
        expect(response).to have_http_status(422)
        post_answer(question.id, %w[a zzz])
        expect(response).to have_http_status(422)
      end.not_to(change { [Spree::QuestionAnswer.count, Spree::SubjectTag.count] })
    end

    it 'gives 422 for empty, missing, non-array, repeated, or two keys on a single question' do
      expect do
        post_answer(question.id, [])
        expect(response).to have_http_status(422)
        post '/api/v2/questionnaires/answers', params: { question_id: question.id }.to_json,
                                               headers: headers.merge('CONTENT_TYPE' => 'application/json')
        expect(response).to have_http_status(422)
        post_answer(question.id, 'a')
        expect(response).to have_http_status(422)
        post_answer(question.id, %w[a a])
        expect(response).to have_http_status(422)
        post_answer(question.id, %w[a b])
        expect(response).to have_http_status(422)
      end.not_to(change { [Spree::QuestionAnswer.count, Spree::SubjectTag.count] })
    end

    it 'accepts several keys on a multi question and writes every tag' do
      multi = build_questionnaire(key: 'multi', questions: [{ prompt: 'm', kind: 'multi', options: [
        { key: 'x', label: 'X', tags: %w[tx shared] }, { key: 'y', label: 'Y', tags: %w[ty shared] }, { key: 'z', label: 'Z', tags: %w[tz] }
      ] }])
      post_answer(multi.questions.first.id, %w[x y])
      expect(response).to have_http_status(200)
      expect(tags_for(anon)).to eq %w[shared tx ty]
    end

    it 'returns 404 for an unknown, missing or inactive question' do
      post_answer(0, ['a'])
      expect(response).to have_http_status(404)
      questionnaire.update!(status: 'draft')
      post_answer(question.id, ['a'])
      expect(response).to have_http_status(404)
      expect(Spree::QuestionAnswer.count).to eq 0
    end

    it 'ignores tags sent in the request' do
      post '/api/v2/questionnaires/answers',
           params: { question_id: question.id, option_keys: ['a'], tags: ['admin'] }.to_json,
           headers: headers.merge('CONTENT_TYPE' => 'application/json')
      expect(tags_for(anon)).to eq ['tag_a']
    end

    it 'maps a unique-index collision to 409 and writes no tags (double tap)' do
      allow(Spree::QuestionAnswer).to receive(:create!).and_raise(ActiveRecord::RecordNotUnique)
      post_answer(question.id, ['a'])
      expect(response).to have_http_status(409)
      expect(Spree::SubjectTag.count).to eq 0
    end
  end

  describe 'concurrent double submit' do
    self.use_transactional_tests = false

    after do
      [Spree::SubjectTag, Spree::QuestionAnswer, Spree::QuestionOption, Spree::Question, Spree::Questionnaire].each(&:delete_all)
    end

    it 'writes tags once and gives the loser a conflict' do
      qid = question.id
      barrier = Queue.new
      results = Array.new(2) do
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            barrier.pop
            SpreeQuestionnaires::Answerer.call(question: Spree::Question.find(qid), subject_key: 'racer', option_keys: ['a'])
            :ok
          rescue SpreeQuestionnaires::Answerer::AlreadyAnswered
            :conflict
          end
        end
      end
      2.times { barrier << true }
      expect(results.map(&:value).sort).to eq %i[conflict ok]
      expect(Spree::QuestionAnswer.where(subject_key: 'racer').count).to eq 1
      expect(tags_for('racer')).to eq ['tag_a']
    end
  end

  describe 'identity' do
    it 'answers under their own key for a logged-in user on a shared device, leaving the first user alone' do
      SpreeExperiments::SubjectResolver.identify!(anon_id: anon, user: user)
      post_answer(question.id, ['a'], auth_for(user))
      expect(tags_for(anon)).to eq ['tag_a']

      get_pending(auth_for(other_user))
      expect(response).to have_http_status(200)
      post_answer(question.id, ['b'], auth_for(other_user))
      expect(response).to have_http_status(200)
      expect(tags_for("user:#{other_user.id}")).to eq ['tag_b']
      expect(tags_for(anon)).to eq ['tag_a']
    end

    it 'evaluates pending on the resolved key after an anonymous subject is linked to a user' do
      post_answer(question.id, ['a'])
      SpreeExperiments::SubjectResolver.identify!(anon_id: anon, user: user)
      get_pending(auth_for(user))
      expect(response).to have_http_status(204)
      post_answer(question.id, ['b'], auth_for(user))
      expect(response).to have_http_status(409)
    end

    it 'sees the same answer from a second device of a linked user' do
      SpreeExperiments::SubjectResolver.identify!(anon_id: anon, user: user)
      post_answer(question.id, ['a'], auth_for(user))
      SpreeExperiments::SubjectResolver.identify!(anon_id: 'device-2', user: user)
      get_pending(auth_for(user, 'X-Experiments-Anon-Id' => 'device-2'))
      expect(response).to have_http_status(204)
    end

    it 'uses audience tags written by an earlier answer' do
      vip = Spree::Audience.create!(name: 'a-tagged', rules: [{ 'attribute' => 'tags', 'op' => 'eq', 'value' => 'tag_a' }])
      build_questionnaire(key: 'followup', position: 5, audience: vip,
                          questions: [{ prompt: 'follow', options: [{ key: 'k', label: 'K' }] }])
      post_answer(question.id, ['a'])
      get_pending
      expect(json['prompt']).to eq 'follow'
    end
  end
end
