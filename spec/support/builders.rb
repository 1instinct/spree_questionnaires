module QuestionnaireBuilders
  def build_questionnaire(key: 'role', status: 'active', surface: 'both', audience: nil, position: 0,
                          reward: { 'kind' => 'confetti', 'duration_ms' => 3000 }, questions: nil)
    questions ||= [{ prompt: 'Which?', kind: 'single',
                     options: [{ key: 'a', label: 'A', tags: ['tag_a'] }, { key: 'b', label: 'B', tags: ['tag_b'] }] }]
    Spree::Questionnaire.create!(
      key: key, name: key, status: status, surface: surface, audience: audience, position: position, reward: reward,
      questions_attributes: questions.each_with_index.map do |q, i|
        { prompt: q[:prompt], kind: q[:kind] || 'single', position: i,
          options_attributes: q[:options].each_with_index.map { |o, j| o.merge(position: j) } }
      end
    )
  end
end

RSpec.configure { |config| config.include QuestionnaireBuilders }
