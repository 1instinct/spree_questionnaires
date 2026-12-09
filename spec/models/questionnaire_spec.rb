require 'spec_helper'

RSpec.describe 'Questionnaire models' do
  describe Spree::Questionnaire do
    def make(attrs = {})
      Spree::Questionnaire.new({ key: 'role', name: 'Role' }.merge(attrs))
    end

    it 'is valid with defaults (draft, both, empty reward)' do
      q = make
      expect(q).to be_valid
      expect(q.status).to eq 'draft'
      expect(q.surface).to eq 'both'
    end

    it 'requires a well-formed unique key' do
      expect(make(key: 'Bad Key')).not_to be_valid
      expect(make(key: '')).not_to be_valid
      make.save!
      expect(make).not_to be_valid
    end

    it 'validates status and surface' do
      expect(make(status: 'x')).not_to be_valid
      expect(make(surface: 'tv')).not_to be_valid
    end

    describe 'reward' do
      it 'accepts a full valid reward' do
        r = { 'kind' => 'confetti', 'title' => 't', 'message' => 'm', 'haptic' => true, 'duration_ms' => 5000 }
        expect(make(reward: r)).to be_valid
        expect(make(reward: { 'kind' => 'none' })).to be_valid
      end

      it 'rejects an unknown kind, long duration, long text, bad haptic and non-objects' do
        expect(make(reward: { 'kind' => 'fireworks' })).not_to be_valid
        expect(make(reward: { 'kind' => 'confetti', 'duration_ms' => 5001 })).not_to be_valid
        expect(make(reward: { 'kind' => 'confetti', 'title' => 'x' * 201 })).not_to be_valid
        expect(make(reward: { 'kind' => 'confetti', 'message' => 'x' * 201 })).not_to be_valid
        expect(make(reward: { 'kind' => 'confetti', 'haptic' => 'yes' })).not_to be_valid
        expect(make(reward: [1])).not_to be_valid
        expect(make(reward: 'oops')).not_to be_valid
      end
    end
  end

  describe Spree::Question do
    let(:questionnaire) { Spree::Questionnaire.create!(key: 'q', name: 'Q') }

    it 'accepts single and multi only' do
      expect(Spree::Question.new(questionnaire: questionnaire, prompt: 'p', kind: 'single')).to be_valid
      expect(Spree::Question.new(questionnaire: questionnaire, prompt: 'p', kind: 'multi')).to be_valid
      expect(Spree::Question.new(questionnaire: questionnaire, prompt: 'p', kind: 'text')).not_to be_valid
    end

    it 'rejects duplicate option keys' do
      q = Spree::Question.new(questionnaire: questionnaire, prompt: 'p',
                              options_attributes: [{ key: 'a', label: 'A' }, { key: 'a', label: 'B' }])
      expect(q).not_to be_valid
    end
  end

  describe Spree::QuestionOption do
    let(:question) do
      Spree::Question.create!(questionnaire: Spree::Questionnaire.create!(key: 'q', name: 'Q'), prompt: 'p')
    end

    def opt(attrs = {})
      Spree::QuestionOption.new({ question: question, key: 'a', label: 'A' }.merge(attrs))
    end

    it 'validates the key format' do
      expect(opt(key: 'Yes')).not_to be_valid
      expect(opt(key: '1a')).not_to be_valid
      expect(opt(key: 'a_1')).to be_valid
    end

    it 'validates tag format and count' do
      expect(opt(tags: %w[good_tag])).to be_valid
      expect(opt(tags: %w[Bad])).not_to be_valid
      expect(opt(tags: ['a b'])).not_to be_valid
      expect(opt(tags: 'x')).not_to be_valid
      expect(opt(tags: [1])).not_to be_valid
      expect(opt(tags: Array.new(11) { |i| "t#{i}" })).not_to be_valid
    end
  end

  describe Spree::QuestionAnswer do
    it 'is unique per question and subject key' do
      qn = build_questionnaire
      question = qn.questions.first
      attrs = { questionnaire: qn, question: question, subject_key: 's1', option_keys: ['a'], answered_at: Time.current }
      Spree::QuestionAnswer.create!(attrs)
      expect(Spree::QuestionAnswer.new(attrs)).not_to be_valid
      expect { Spree::QuestionAnswer.new(attrs).save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
      expect(Spree::QuestionAnswer.new(attrs.merge(subject_key: 's2'))).to be_valid
    end
  end
end
