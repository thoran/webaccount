# test/WebAccount/Framework/DOM_test.rb

require_relative '../../../lib/WebAccount/Framework/DOM'

require 'minitest/autorun'
require 'minitest-spec-context'

class DOMPageDummy
  attr_reader :scripts

  def initialize(settled)
    @settled = settled
    @scripts = []
  end

  def execute_script(script, *arguments)
    @scripts << [script, *arguments]
    @settled
  end
end

describe WebAccount::Framework::DOM do
  describe "#quiet_period" do
    it "is half a second by default" do
      _(WebAccount::Framework::DOM.new.quiet_period).must_equal(0.5)
    end

    it "is the quiet period given" do
      _(WebAccount::Framework::DOM.new(quiet_period: 1).quiet_period).must_equal(1)
    end

    it "is the quiet period set" do
      dom = WebAccount::Framework::DOM.new
      dom.quiet_period = 0.25
      _(dom.quiet_period).must_equal(0.25)
    end
  end

  describe "#present?" do
    it "is true of any page" do
      _(WebAccount::Framework::DOM.new.present?(Object.new)).must_equal(true)
    end
  end

  describe "#settled?" do
    it "asks the page whether it has been unchanged for the quiet period, in milliseconds" do
      page = DOMPageDummy.new(true)
      _(WebAccount::Framework::DOM.new(quiet_period: 0.25).settled?(page)).must_equal(true)
      _(page.scripts).must_equal([[WebAccount::Framework::DOM::SETTLED_SCRIPT, 250.0]])
    end

    it "is false where the page has changed within it" do
      _(WebAccount::Framework::DOM.new.settled?(DOMPageDummy.new(false))).must_equal(false)
    end

    it "is false where the page answers nothing" do
      _(WebAccount::Framework::DOM.new.settled?(DOMPageDummy.new(nil))).must_equal(false)
    end
  end
end
