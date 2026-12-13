# test/WebAccount/Framework/Angular_test.rb

require_relative '../../../lib/WebAccount/Framework/Angular'

require 'minitest/autorun'
require 'minitest-spec-context'

class AngularPageDummy
  def initialize(answers)
    @answers = answers
  end

  def execute_script(script)
    @answers.fetch(script)
  end
end

describe WebAccount::Framework::Angular do
  def page(present: true, settled: true)
    AngularPageDummy.new(
      WebAccount::Framework::Angular::PRESENT_SCRIPT => present,
      WebAccount::Framework::Angular::SETTLED_SCRIPT => settled
    )
  end

  describe ".present?" do
    it "is true where the page has Angular's testabilities" do
      _(WebAccount::Framework::Angular.present?(page(present: true))).must_equal(true)
    end

    it "is false where it hasn't" do
      _(WebAccount::Framework::Angular.present?(page(present: false))).must_equal(false)
    end

    it "is false where the page answers nothing" do
      _(WebAccount::Framework::Angular.present?(page(present: nil))).must_equal(false)
    end
  end

  describe ".settled?" do
    it "is true where every testability is stable" do
      _(WebAccount::Framework::Angular.settled?(page(settled: true))).must_equal(true)
    end

    it "is false where any isn't" do
      _(WebAccount::Framework::Angular.settled?(page(settled: false))).must_equal(false)
    end
  end
end
