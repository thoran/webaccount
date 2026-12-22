# webaccount.rb
# WebAccount

require 'selenium-webdriver'
require_relative './Thoran/Selenium'
require_relative './WebAccount/Diagnostics'
require_relative './WebAccount/Framework/Angular'
require_relative './WebAccount/Framework/DOM'
require_relative './WebAccount/VERSION'

class WebAccount
  # The defaults, which a sub-class's own PAGE_SELECTORS overrides key by key.
  PAGE_SELECTORS = {
    login_page_username_field_selector: {name: 'username'},
    login_page_password_field_selector: {name: 'password'},
    login_page_submit_button_selector: {xpath: '//input[@type="submit" and @value="Login"]'},
    logout_button_selector: {xpath: '//input[@type="submit" and @value="Logout"]'},
  }

  FRAMEWORKS = [Framework::Angular]

  class BrowserStarted < RuntimeError; end

  attr_accessor :username
  attr_accessor :password
  attr_accessor :frameworks
  attr_accessor :fallback
  attr_accessor :settle_timeout
  attr_reader :download_directory

  def login(username: nil, password: nil)
    @logged_in = false
    username ||= self.username
    password ||= self.password
    validate_args(login_page_url: login_page_url, username: username, password: password)
    driver.attempt do
      get_login_page
      enter_username(username)
      enter_password(password)
      wait_until_settled if settle_timeout.positive?
      login_page_submit_button.click
    end
    @logged_in = driver_wait.until do
      driver.element_present?(logout_button_selector.keys.first, logout_button_selector.values.first)
    end
  end

  # Not an alias, which would run this login even where a sub-class has its own.
  def logon(...)
    login(...)
  end

  def logout
    validate_args(logged_out_selector: logged_out_selector)
    logout_button.click
    if logged_out?
      @logged_in = false
    end
  end

  def logoff(...)
    logout(...)
  end

  def shutdown
    logout if logged_in?
  ensure
    @driver&.quit
    @driver = nil
    @logged_in = false
  end

  def driver
    @driver ||= Selenium::WebDriver.for(browser, options: driver_options).tap{|driver| resize_window(driver)}
  end

  # Gives up after the timeout rather than raising, since a page which keeps polling may never settle.
  def wait_until_settled(timeout: settle_timeout)
    deadline = monotonic_now + timeout
    settle_wait(deadline).until{document_loaded?}
    check = settling_check
    settle_wait(deadline).until{check.settled?(driver)} if check
    true
  rescue Selenium::WebDriver::Error::TimeoutError
    warn "The page didn't settle within #{timeout}s."
    false
  end

  # predicate methods

  def logged_in?
    @logged_in
  end

  def logged_out?
    driver_wait.until do
      driver.element_present?(logged_out_selector.keys.first, logged_out_selector.values.first)
    end
  end

  def still_logged_in?
    @logged_in = driver.element_present?(logout_button_selector.keys.first, logout_button_selector.values.first)
  end

  # browser options

  def browser=(browser)
    raise_if_started(:browser)
    @browser = browser
  end

  def driver_options=(driver_options)
    raise_if_started(:driver_options)
    @driver_options = driver_options
  end

  def profile_directory=(profile_directory)
    raise_if_started(:profile_directory)
    @profile_directory = profile_directory && File.expand_path(profile_directory)
  end

  def download_directory=(download_directory)
    raise_if_started(:download_directory)
    @download_directory = File.expand_path(download_directory || default_download_directory)
  end

  def headless=(headless)
    raise_if_started(:headless)
    @headless = headless
  end

  def window_size=(window_size)
    @window_width, @window_height = window_size
    resize_window(@driver) if @driver
  end

  def window_width=(window_width)
    @window_width = window_width
    resize_window(@driver) if @driver
  end

  def window_height=(window_height)
    @window_height = window_height
    resize_window(@driver) if @driver
  end

  def user_agent=(user_agent)
    raise_if_started(:user_agent)
    @user_agent = user_agent
  end

  # page selectors

  attr_writer :login_page_url
  attr_writer :login_page_username_field_selector
  attr_writer :login_page_password_field_selector
  attr_writer :login_page_submit_button_selector
  attr_writer :logout_button_selector
  attr_writer :logged_out_selector

  def login_page_url
    @login_page_url || page_selectors[:login_page_url]
  end

  def login_page_username_field_selector
    @login_page_username_field_selector || page_selectors[:login_page_username_field_selector]
  end

  def login_page_password_field_selector
    @login_page_password_field_selector || page_selectors[:login_page_password_field_selector]
  end

  def login_page_submit_button_selector
    @login_page_submit_button_selector || page_selectors[:login_page_submit_button_selector]
  end

  def logout_button_selector
    @logout_button_selector || page_selectors[:logout_button_selector]
  end

  def logged_out_selector
    @logged_out_selector || page_selectors[:logged_out_selector]
  end

  private

  def initialize(
    username: nil, password: nil,
    browser: nil, driver_options: nil,
    profile_directory: nil, download_directory: nil,
    headless: false, window_size: nil, window_width: nil, window_height: nil, user_agent: nil,
    login_page_url: nil,
    login_page_username_field_selector: nil, login_page_password_field_selector: nil,
    login_page_submit_button_selector: nil,
    logout_button_selector: nil,
    logged_out_selector: nil,
    frameworks: FRAMEWORKS, fallback: Framework::DOM.new, settle_timeout: 2
  )
    @username, @password = username, password
    self.browser, self.driver_options = browser, driver_options
    self.profile_directory, self.download_directory = profile_directory, download_directory
    self.headless, self.user_agent = headless, user_agent
    self.window_size = window_size
    self.window_width = window_width if window_width
    self.window_height = window_height if window_height
    @login_page_url = login_page_url
    @login_page_username_field_selector, @login_page_password_field_selector = login_page_username_field_selector, login_page_password_field_selector
    @login_page_submit_button_selector = login_page_submit_button_selector
    @logout_button_selector = logout_button_selector
    @logged_out_selector = logged_out_selector
    @frameworks, @fallback, @settle_timeout = frameworks, fallback, settle_timeout
  end

  def validate_args(args)
    missing_args = []
    args.each do |arg_name, value|
      missing_args << arg_name unless value
    end
    return if missing_args.empty?
    aggregate_error = missing_args.join(', ')
    copula = missing_args.count > 1 ? 'are' : 'is'
    raise ArgumentError, "#{aggregate_error} #{copula} missing."
  end

  # driver construction

  def raise_if_started(option)
    return unless @driver
    raise BrowserStarted, "#{option} can't be set once the browser has started."
  end

  def resize_window(driver)
    return unless @window_width || @window_height
    window = driver.manage.window
    window.resize_to(@window_width || window.size.width, @window_height || window.size.height)
  end

  def default_browser
    :chrome
  end

  def default_download_directory
    File.join('~', 'Downloads')
  end

  def browser
    (@browser || default_browser).to_sym.downcase
  end

  def default_driver_options
    case browser
    when :chrome then default_chrome_options
    when :firefox then default_firefox_options
    end
  end

  # Chromedriver starts Chrome with a temporary profile unless given one. PDFs, which Chrome would otherwise show itself, are saved like anything else.
  def default_chrome_options
    Selenium::WebDriver::Chrome::Options.new.tap do |o|
      o.add_argument("--user-data-dir=#{@profile_directory}") if @profile_directory
      o.add_argument('--headless=new') if @headless
      o.add_argument("--user-agent=#{@user_agent}") if @user_agent
      o.add_argument('--disable-blink-features=AutomationControlled')
      o.exclude_switches << 'enable-automation'
      o.add_preference(:credentials_enable_service, false)
      o.add_preference(:download, default_directory: @download_directory, prompt_for_download: false, directory_upgrade: true, extensions_to_open: '')
      o.add_preference(:plugins, always_open_pdf_externally: true)
    end
  end

  # Geckodriver starts Firefox with a temporary profile unless given one with -profile, which it uses in place. Firefox has no preference which masks navigator.webdriver. PDFs, which it would otherwise show itself, are saved like anything else.
  def default_firefox_options
    Selenium::WebDriver::Firefox::Options.new.tap do |o|
      if @profile_directory
        o.add_argument('-profile')
        o.add_argument(@profile_directory)
      end
      o.add_argument('-headless') if @headless
      o.add_preference('general.useragent.override', @user_agent) if @user_agent
      o.add_preference('signon.rememberSignons', false)
      o.add_preference('browser.download.folderList', 2)
      o.add_preference('browser.download.dir', @download_directory)
      o.add_preference('browser.download.useDownloadDir', true)
      o.add_preference('browser.download.always_ask_before_handling_new_types', false)
      o.add_preference('browser.download.start_downloads_in_tmp_dir', false)
      o.add_preference('browser.download.alwaysOpenPanel', false)
      o.add_preference('browser.download.open_pdf_attachments_inline', false)
      o.add_preference('pdfjs.disabled', true)
    end
  end

  def driver_options
    @driver_options || default_driver_options
  end

  # waiting

  # For navigation: a submit, the authentication behind it, and the redirect.
  def default_wait_timeout
    30
  end

  def driver_wait
    @driver_wait ||= Selenium::WebDriver::Wait.new(timeout: default_wait_timeout)
  end

  # For lookups: the element should already be on a page which has loaded.
  def default_find_timeout
    5
  end

  def find_wait
    @find_wait ||= Selenium::WebDriver::Wait.new(timeout: default_find_timeout)
  end

  # For downloads: a file arriving, which takes as long as it's large.
  def default_download_timeout
    120
  end

  def download_wait
    @download_wait ||= Selenium::WebDriver::Wait.new(timeout: default_download_timeout)
  end

  # A JavaScript error, as where the page changes under a check, counts as not yet settled rather than ending the login.
  def settle_wait(deadline)
    Selenium::WebDriver::Wait.new(timeout: [deadline - monotonic_now, 0].max, interval: 0.1, ignore: Selenium::WebDriver::Error::JavascriptError)
  end

  def document_loaded?
    driver.execute_script('return document.readyState;') == 'complete'
  end

  def settling_check
    frameworks.find{|framework| framework.present?(driver)} || fallback
  rescue Selenium::WebDriver::Error::JavascriptError
    fallback
  end

  def monotonic_now
    Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end

  def find(selector)
    find_wait.until{driver.find_element(selector.keys.first, selector.values.first)}
  end

  def wait_for(selector)
    driver_wait.until{driver.find_elements(selector.keys.first, selector.values.first).any?(&:displayed?)}
  end

  # page interaction

  # Found afresh on each attempt, so as an element replaced by a redrawn page is retried rather than ending in StaleElementReferenceError. One which isn't displayed, such as a link in a closed menu, is clicked by JavaScript.
  def click(selector)
    driver.attempt do
      element = find(selector)
      element.displayed? ? element.click : driver.execute_script('arguments[0].click();', element)
    end
  end

  def stale?(element)
    element.displayed?
    false
  rescue Selenium::WebDriver::Error::StaleElementReferenceError
    true
  end

  # By JavaScript, so as a date picker or the like doesn't open over the field; the change event is for the page's own handlers.
  def set_value(element, value)
    driver.execute_script("arguments[0].value = arguments[1]; arguments[0].dispatchEvent(new Event('change', {bubbles: true}));", element, value)
  end

  # downloads

  # Waits up to default_download_timeout for a finished download.
  def wait_for_download(since:, extension: 'csv')
    download_wait.until{newest_download(since: since, extension: extension)}
  end

  # The newest finished file with that extension in download_directory changed at or after since; nil where there's none.
  def newest_download(since:, extension: 'csv')
    Dir.glob("*.#{extension}", base: @download_directory)
      .map{|basename| File.join(@download_directory, basename)}
      .select{|filename| File.mtime(filename) >= since && !downloading?(filename)}
      .max_by{|filename| File.mtime(filename)}
  end

  # Chrome downloads into <name>.crdownload, and renames it <name> once done. Firefox makes an empty <name> at once, and downloads into <stem>.<random>.<extensions>.part beside it, the stem being the name up to its first dot.
  def downloading?(filename)
    basename = File.basename(filename)
    stem, extensions = basename.split('.', 2)
    firefox_part_file = /\A#{Regexp.escape(stem)}\.([^.]+\.)?#{Regexp.escape(extensions.to_s)}\.part\z/
    Dir.children(File.dirname(filename)).any?{|child| child == "#{basename}.crdownload" || child.match?(firefox_part_file)}
  end

  def page_selectors
    PAGE_SELECTORS.merge(self.class::PAGE_SELECTORS.compact)
  end

  # logging in

  def login_page
    driver.get(login_page_url)
  end
  alias_method :get_login_page, :login_page

  def enter_username(username = nil)
    username ||= self.username
    username_field.send_keys(username)
  end

  def username_field
    find(login_page_username_field_selector)
  end

  def enter_password(password = nil)
    password ||= self.password
    password_field.send_keys(password)
  end

  def password_field
    find(login_page_password_field_selector)
  end

  def login_page_submit_button
    find(login_page_submit_button_selector)
  end

  # logging out

  def logout_button
    find(logout_button_selector)
  end
end
