require 'spec_helper'

RSpec.describe SpreeQuestionnaires::Pending do
  def pending(subject_key: 's1', surface: 'app', attrs: {})
    described_class.call(subject_key: subject_key, surface: surface, attrs: attrs)
  end

  def answer!(question, subject_key = 's1')
    Spree::QuestionAnswer.create!(questionnaire: question.questionnaire, question: question, subject_key: subject_key,
                                  option_keys: ['a'], answered_at: Time.current)
  end

  it 'returns the first active questionnaire by position' do
    build_questionnaire(key: 'second', position: 2)
    first = build_questionnaire(key: 'first', position: 1)
    expect(pending).to eq first.questions.first
  end

  it 'ignores draft and archived questionnaires' do
    build_questionnaire(key: 'd', status: 'draft')
    build_questionnaire(key: 'z', status: 'archived')
    expect(pending).to be_nil
  end

  it 'skips answered questions and moves to the next questionnaire, per subject' do
    one = build_questionnaire(key: 'one', position: 1)
    two = build_questionnaire(key: 'two', position: 2)
    answer!(one.questions.first)
    expect(pending).to eq two.questions.first
    expect(pending(subject_key: 'other')).to eq one.questions.first
    answer!(two.questions.first)
    expect(pending).to be_nil
  end

  it 'returns the unanswered question inside a multi-question questionnaire' do
    opts = [{ key: 'a', label: 'A' }]
    qn = build_questionnaire(questions: [{ prompt: 'one', options: opts }, { prompt: 'two', options: opts }])
    answer!(qn.questions.first)
    expect(pending).to eq qn.questions.second
  end

  it 'never returns a questionnaire with no questions' do
    Spree::Questionnaire.create!(key: 'empty', name: 'e', status: 'active')
    expect(pending).to be_nil
  end

  it 'never returns a questionnaire where a question has no options' do
    Spree::Questionnaire.create!(key: 'bad', name: 'b', status: 'active',
                                 questions_attributes: [{ prompt: 'p', position: 0 }])
    expect(pending).to be_nil
  end

  it 'returns nil for the wrong surface and for an unknown surface' do
    build_questionnaire(surface: 'site')
    expect(pending(surface: 'app')).to be_nil
    expect(pending(surface: 'site')).not_to be_nil
    expect(pending(surface: 'tv')).to be_nil
    build_questionnaire(key: 'both_one', surface: 'both')
    expect(pending(surface: 'app')).not_to be_nil
  end

  describe 'audience' do
    let(:audience) { Spree::Audience.create!(name: 'ios', rules: [{ 'attribute' => 'platform', 'op' => 'eq', 'value' => 'ios' }]) }
    let(:tagged) { Spree::Audience.create!(name: 'tagged', rules: [{ 'attribute' => 'tags', 'op' => 'eq', 'value' => 'vip' }]) }

    it 'matches request attributes' do
      build_questionnaire(audience: audience)
      expect(pending(attrs: { platform: 'android' })).to be_nil
      expect(pending(attrs: { 'platform' => 'ios' })).not_to be_nil
    end

    it "matches against the subject's stored tags" do
      build_questionnaire(audience: tagged)
      expect(pending).to be_nil
      Spree::SubjectTag.create!(subject_key: 's1', tag: 'vip')
      expect(pending).not_to be_nil
      expect(pending(subject_key: 's2')).to be_nil
    end
  end
end
