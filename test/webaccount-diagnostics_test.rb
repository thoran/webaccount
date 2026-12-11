# test/webaccount-diagnostics_test.rb

require 'minitest/autorun'
require 'minitest-spec-context'
require 'rbconfig'

LIB_DIRECTORY = File.expand_path('../lib', __dir__)

def answer_after(library, expression)
  IO.popen([RbConfig.ruby, '-I', LIB_DIRECTORY, '-e', "require '#{library}'; print(#{expression})"], &:read)
end

describe "webaccount-diagnostics" do
  context "with webaccount alone" do
    it "defines WebAccount::Diagnostics" do
      _(answer_after('webaccount', "defined?(WebAccount::Diagnostics)")).must_equal('constant')
    end

    it "leaves the driver without it" do
      _(answer_after('webaccount', "Selenium::WebDriver::Driver.include?(WebAccount::Diagnostics)")).must_equal('false')
    end
  end

  context "with webaccount-diagnostics" do
    it "includes WebAccount::Diagnostics into the driver" do
      _(answer_after('webaccount-diagnostics', "Selenium::WebDriver::Driver.include?(WebAccount::Diagnostics)")).must_equal('true')
    end

    it "gives the driver page_outline and watch_elements" do
      _(answer_after('webaccount-diagnostics', "%i{page_outline watch_elements}.all?{|name| Selenium::WebDriver::Driver.method_defined?(name)}")).must_equal('true')
    end
  end
end
