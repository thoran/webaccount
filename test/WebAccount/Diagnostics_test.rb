# test/WebAccount/Diagnostics_test.rb

require 'selenium-webdriver'
require_relative '../../lib/WebAccount/Diagnostics'

require 'minitest/autorun'
require 'minitest-spec-context'

class OutlinedElement
  attr_reader :tag_name, :text

  def displayed?
    @displayed
  end

  def enabled?
    @enabled
  end

  def attribute(name)
    raise "A field's value was read." if name == 'value'
    @attributes[name]
  end

  private

  def initialize(tag_name: 'input', text: '', displayed: true, enabled: true, **attributes)
    @tag_name = tag_name
    @text = text
    @displayed = displayed
    @enabled = enabled
    @attributes = attributes.transform_keys(&:to_s)
  end
end

class PageOutlineDummy
  include WebAccount::Diagnostics

  attr_reader :current_url

  def find_elements(how, what)
    @elements.fetch(what, [])
  end

  private

  def initialize(current_url:, elements: {})
    @current_url = current_url
    @elements = elements
  end
end

describe "WebAccount::Diagnostics#page_outline" do
  let(:email){OutlinedElement.new(type: 'email', name: 'email', id: 'login-email', autocomplete: 'username', value: 'investor@example.com')}
  let(:password){OutlinedElement.new(type: 'password', name: 'password', autocomplete: 'current-password', enabled: false, value: 'secret')}
  let(:submit){OutlinedElement.new(tag_name: 'button', type: 'submit', text: " Log in \n", enabled: false)}
  let(:shown_error){OutlinedElement.new(tag_name: 'mat-error', text: ' Invalid email or password. ')}
  let(:hidden_error){OutlinedElement.new(tag_name: 'div', text: '', displayed: false)}
  let(:recaptcha){OutlinedElement.new(tag_name: 'iframe', src: 'https://www.google.com/recaptcha/api2/anchor?k=site-key')}
  let(:blank){OutlinedElement.new(tag_name: 'iframe', src: nil)}

  let(:driver) do
    PageOutlineDummy.new(
      current_url: 'https://example.com/login?next=%2Faccount',
      elements: {
        'input' => [email, password],
        'button' => [submit],
        WebAccount::Diagnostics::ALERT_SELECTOR => [shown_error, hidden_error],
        'iframe' => [recaptcha, blank]
      }
    )
  end

  it "gives the path of the page, without its query" do
    _(driver.page_outline[:path]).must_equal('/login')
  end

  it "describes each input without its value" do
    _(driver.page_outline[:inputs]).must_equal([
      {type: 'email', name: 'email', id: 'login-email', autocomplete: 'username', displayed: true, enabled: true},
      {type: 'password', name: 'password', id: nil, autocomplete: 'current-password', displayed: true, enabled: false}
    ])
  end

  it "describes each button, with its text stripped" do
    _(driver.page_outline[:buttons]).must_equal([{type: 'submit', text: 'Log in', displayed: true, enabled: false}])
  end

  it "gives the displayed alerts alone" do
    _(driver.page_outline[:alerts]).must_equal([{tag: 'mat-error', text: 'Invalid email or password.'}])
  end

  it "gives each iframe's host alone, and nil for one without a source" do
    _(driver.page_outline[:iframes]).must_equal(['www.google.com', nil])
  end
end

class WatchedElement
  def displayed?
    @displayed
  end

  def enabled?
    @enabled
  end

  def attribute(name)
    {'class' => @class_name, 'aria-disabled' => @aria_disabled}.fetch(name)
  end

  private

  def initialize(displayed: true, enabled: true, class_name: nil, aria_disabled: nil)
    @displayed = displayed
    @enabled = enabled
    @class_name = class_name
    @aria_disabled = aria_disabled
  end
end

class WatchElementsDummy
  include WebAccount::Diagnostics

  attr_reader :sleeps

  def find_elements(selector)
    found = @pages.first.fetch(selector)
    raise Selenium::WebDriver::Error::StaleElementReferenceError if found == :stale
    found
  end

  def sleep(seconds)
    @sleeps << seconds
    @pages.shift if @pages.size > 1
  end

  private

  def initialize(pages:, ticks:)
    @pages = pages
    @ticks = ticks
    @sleeps = []
  end

  def monotonic_now
    @ticks.shift
  end
end

describe "WebAccount::Diagnostics#watch_elements" do
  let(:submit_selector){{css: 'button[type="submit"]'}}
  let(:form_selector){{css: 'form'}}
  let(:selectors){{submit: submit_selector, form: form_selector}}
  let(:disabled_submit){WatchedElement.new(enabled: false, class_name: 'submit')}
  let(:enabled_submit){WatchedElement.new(class_name: 'submit')}
  let(:invalid_form){WatchedElement.new(class_name: 'ng-invalid')}
  let(:valid_form){WatchedElement.new(class_name: 'ng-valid')}

  def watch(driver, **options)
    changes = []
    states = driver.watch_elements(selectors, **{seconds: 1}.merge(options)){|elapsed, name, state| changes << [elapsed, name, state]}
    [changes, states]
  end

  it "yields each element's first state, then only its changes, with the seconds elapsed" do
    driver = WatchElementsDummy.new(
      pages: [
        {submit_selector => [disabled_submit], form_selector => [invalid_form]},
        {submit_selector => [disabled_submit], form_selector => [invalid_form]},
        {submit_selector => [enabled_submit], form_selector => [valid_form]}
      ],
      ticks: [10.0, 10.0, 10.25, 10.5, 11.0]
    )
    changes, _states = watch(driver)
    _(changes.map{|elapsed, name, state| [elapsed, name, state[:enabled], state[:class]]}).must_equal([
      [0.0, :submit, false, 'submit'],
      [0.0, :form, true, 'ng-invalid'],
      [0.5, :submit, true, 'submit'],
      [0.5, :form, true, 'ng-valid']
    ])
  end

  it "returns the last state of each element" do
    driver = WatchElementsDummy.new(pages: [{submit_selector => [enabled_submit], form_selector => [valid_form]}], ticks: [0.0, 0.0, 2.0])
    _changes, states = watch(driver)
    _(states).must_equal({
      submit: {present: true, displayed: true, enabled: true, class: 'submit', aria_disabled: nil},
      form: {present: true, displayed: true, enabled: true, class: 'ng-valid', aria_disabled: nil}
    })
  end

  it "says when an element isn't on the page" do
    driver = WatchElementsDummy.new(pages: [{submit_selector => [], form_selector => [valid_form]}], ticks: [0.0, 0.0, 2.0])
    _changes, states = watch(driver)
    _(states[:submit]).must_equal({present: false})
  end

  it "says when an element went stale while being looked at" do
    driver = WatchElementsDummy.new(pages: [{submit_selector => :stale, form_selector => [valid_form]}], ticks: [0.0, 0.0, 2.0])
    _changes, states = watch(driver)
    _(states[:submit]).must_equal({stale: true})
  end

  it "waits the interval between looks" do
    driver = WatchElementsDummy.new(pages: [{submit_selector => [enabled_submit], form_selector => [valid_form]}], ticks: [0.0, 0.0, 0.4, 2.0])
    watch(driver, interval: 0.25)
    _(driver.sleeps).must_equal([0.25, 0.25])
  end

  it "works without a block" do
    driver = WatchElementsDummy.new(pages: [{submit_selector => [enabled_submit], form_selector => [valid_form]}], ticks: [0.0, 0.0, 2.0])
    _(driver.watch_elements(selectors, seconds: 1).keys).must_equal([:submit, :form])
  end
end
