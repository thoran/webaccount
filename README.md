# webaccount


## Description

Easily log into web accounts by supplying just a username and password, the URL of the login page, and a few selectors for page elements to a sub-class of WebAccount.


## Installation

Add this line to your application's Gemfile:

```ruby
gem 'webaccount'
```

And then execute:

```shell
$ bundle install
```

Or install it yourself as:

```shell
$ gem install webaccount
```


## Usage

### Instantiation

#### 1. With WebAccount's defaults

```ruby
  require 'webaccount'

  class MyAccount < WebAccount
    PAGE_SELECTORS = {
      login_page_url: nil, # There are no defaults, so something like 'https://mysite.com/login' is required.
      login_page_username_field_selector: nil, # Will default to: {name: 'username'}
      login_page_password_field_selector: nil, # Will default to: {name: 'password'}
      login_page_submit_button_selector: nil, # Will default to: {xpath: '//input[@type="submit" and @value="Login"]'}
      logout_button_selector: nil, # Will default to: {xpath: '//input[@type="submit" and @value="Logout"]'}
      logged_out_selector: nil, # No default value for this, and logout and shutdown require it.
    }
  end

  MyAccount.new(username: username, password: password)
  # => #<MyAccount @username=username, @password=password...>
```

#### 2. With supplied values

```ruby
  require 'webaccount'

  class MyAccount < WebAccount
    PAGE_SELECTORS = {
      login_page_url: 'https://mysite.com/login',
      login_page_username_field_selector: {id: 'username'},
      login_page_password_field_selector: {id: 'password'},
      login_page_submit_button_selector: {xpath: '//button[@type="submit" and @value="Login"]'},
      logout_button_selector: {css: '#button-logout'},
      logged_out_selector: {xpath: '//div[@class="logged-out"]'},
    }
  end

  MyAccount.new(username: username, password: password)
  # => #<MyAccount @username=username, @password=password...>
```

WebAccount reads a sub-class's `PAGE_SELECTORS` itself, so the sub-class needn't override `initialize`. Each key is also a keyword of `new`, and has a setter, either of which wins over the sub-class's value:

```ruby
  MyAccount.new(username: username, password: password, login_page_url: 'https://test.mysite.com/login')

  my_account = MyAccount.new(username: username, password: password)
  my_account.login_page_url = 'https://test.mysite.com/login'
```

`login` raises `ArgumentError` before starting the browser, naming whichever of the login page URL, the username and the password are missing. `logout` likewise names a missing logged-out selector.

### Where each page selector comes from

Each value is found by a public reader of the same name as its keyword, as `login_page_url` or `logout_button_selector`, which takes the first of:

1. the value given to `new` or set;
2. that key of `page_selectors`, which is the sub-class's `PAGE_SELECTORS` merged over WebAccount's.

WebAccount's `PAGE_SELECTORS` holds the defaults for the four selectors on the login page and the logout button. A key the sub-class leaves out, or gives as `nil`, keeps WebAccount's default. The login page URL and the logged-out selector have no default.

So a sub-class can give its values at any of three levels, from the coarsest to the finest.

`PAGE_SELECTORS`, for values which are fixed, as in 1 and 2 above.

`page_selectors`, for a set of values which has to be worked out, or which differs from a parent's. Overriding it replaces `PAGE_SELECTORS` for every reader, and a sub-class of a sub-class can keep its parent's values and change some:

```ruby
  class MyBusinessAccount < MyAccount
    private

    def page_selectors
      super.merge(login_page_url: 'https://business.mysite.com/login')
    end
  end
```

A single reader, for one value which has to be worked out. Starting with `super ||` keeps the keyword winning:

```ruby
  class MyAccount < WebAccount
    PAGE_SELECTORS = {...}

    def login_page_url
      super || "https://mysite.com/login?t=#{Time.now.to_i}"
    end
  end
```

### Choosing a browser

`browser` is passed to `Selenium::WebDriver.for`, so it accepts whatever Selenium does: `:chrome`, `:firefox`, `:safari`, `:edge`, `:ie`. It defaults to `:chrome`, and a String or a capitalised Symbol is fine.

```ruby
  MyAccount.new(username: username, password: password, browser: :firefox)
```

### Driver options

For Chrome and Firefox, WebAccount builds the options itself:

- With `profile_directory`, the browser starts with that profile, kept between runs, so that a site sees a returning browser. Without it, the browser gets a fresh temporary profile each time.
- With `download_directory`, which defaults to `~/Downloads`, the browser downloads there without asking where, and opens nothing it downloads. Both save PDFs rather than showing them.
- With `headless: true`, the browser runs without a window.
- With `user_agent`, the browser sends that string in place of its own. Leave it unset unless a site needs it: a fixed string goes out of date, and a user agent that disagrees with the browser actually running is itself a sign of automation.
- Neither browser offers to save passwords.
- Chrome's automation flags are masked. Firefox has no preference that masks `navigator.webdriver`.

```ruby
  MyAccount.new(
    username: username, password: password,
    browser: :firefox,
    profile_directory: '~/.my_account/profile',
    download_directory: '~/statements',
    headless: true,
    window_size: [1280, 800]
  )
```

For any other browser, the options are nil, which is Selenium's own default.

`window_size`, a width and a height, sizes the window once the browser has started, for any browser. A site's layout depends on the window's width, and a narrow window, as a headless browser may start with, can get a mobile layout whose selectors differ. `window_width` and `window_height` give one dimension each, the window keeping its current size in a dimension not given. Given to `new` together with `window_size`, they win over it; set afterwards, whichever is set last wins.

`driver_options` replaces all of this, apart from `window_size`. It is passed to `Selenium::WebDriver.for` as `options:`.

```ruby
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument('--lang=en-AU')

  MyAccount.new(username: username, password: password, driver_options: options)
```

Or in a sub-class, if every instance should be configured the same way. Starting from `super` keeps WebAccount's options for whichever browser is set, nil for one it builds none for:

```ruby
  class MyAccount < WebAccount
    private

    def default_driver_options
      super.tap do |options|
        options.add_argument('--lang=en-AU') if browser == :chrome
      end
    end
  end
```

### Setting browser options after construction

Each of `browser`, `driver_options`, `profile_directory`, `download_directory`, `headless`, `window_size`, `window_width`, `window_height`, and `user_agent` has a setter as well as a keyword of `new`. They're read when the browser starts, which is the first time `driver` is called, normally in `login`, or the first time after `shutdown`, so a setter called before then takes effect. Given nil, `download_directory` goes back to `~/Downloads`.

```ruby
  account = MyAccount.new
  account.username = username
  account.password = password
  account.browser = :firefox
  account.profile_directory = '~/.my_account/profile'
  account.download_directory = '~/statements'
  account.headless = true
  account.window_width = 1280
  account.window_height = 800
  account.user_agent = user_agent
  account.login
```

Once the browser has started, until `shutdown`:

- `window_size=`, `window_width=`, and `window_height=` resize the running browser's window, as any browser can be resized at any time.
- `browser=`, `driver_options=`, `profile_directory=`, `download_directory=`, `headless=`, and `user_agent=` raise `WebAccount::BrowserStarted`, naming the option, since each is fixed when the browser launches, and changing it would mean starting another browser.

### Timeouts

There are three, each overridable in a sub-class:

| Method | Default | Waits for |
| --- | --- | --- |
| `default_find_timeout` | 5s | An element on a page which has already loaded. |
| `default_wait_timeout` | 30s | Navigation: a submit, the authentication behind it, and the redirect. |
| `default_download_timeout` | 120s | A download to finish, which takes as long as the file is large. |

How long `login` waits for the page to settle is `settle_timeout`, a keyword, under Waiting for the page to settle.

```ruby
  class SlowAccount < WebAccount
    private

    def default_wait_timeout
      60
    end
  end
```

### Logging in, out, and shutting down

```ruby
  require 'webaccount'

  class MyAccount < WebAccount; end

  my_account = MyAccount.new(username: username, password: password)
  my_account.login
  my_account.logout
  my_account.shutdown # If necessary it logs out, and then, even if logging out fails, kills the selenium session.
```

After `shutdown`, the account is logged out and has no browser, so the browser options can be set again, and the next `login` starts a new browser with them. Where no browser has started, `shutdown` starts none.

### Waiting for the page to settle

`login` waits, between entering the password and submitting it, for the page to settle. First the document has to have loaded. Then the first framework in `frameworks` which is on the page has to say it has nothing left to do, or, where none is, `fallback` has to. It waits up to `settle_timeout`, 2 seconds by default, for both together, and submits whether or not the page has settled by then, since a page which keeps polling may never settle, warning where it hasn't.

`frameworks` defaults to `WebAccount::FRAMEWORKS`, every framework WebAccount knows of, which is `WebAccount::Framework::Angular`. Angular is on a page where it offers its testabilities, as an app bootstrapped from a module does, and a standalone one does with `provideProtractorTestingSupport()`.

`fallback` defaults to a `WebAccount::Framework::DOM`, which is on every page, and has settled once nothing on the page has changed for its `quiet_period`, half a second by default. It watches for changes from when it's first asked, so it waits at least the quiet period.

```ruby
  MyAccount.new(username: username, password: password, settle_timeout: 5)
  MyAccount.new(username: username, password: password, fallback: WebAccount::Framework::DOM.new(quiet_period: 1))
  MyAccount.new(username: username, password: password, frameworks: [], fallback: nil) # Waits for the document alone.
  MyAccount.new(username: username, password: password, settle_timeout: 0) # Doesn't wait.
```

A framework is any object answering `present?(driver)` and `settled?(driver)`, so one WebAccount doesn't have can be given alongside, or as the fallback:

```ruby
  MyAccount.new(username: username, password: password, frameworks: WebAccount::FRAMEWORKS + [MyFramework])
```

A JavaScript error while waiting, as where the page changes under a check, counts as not yet settled.

`wait_until_settled` waits the same way anywhere else, such as after a click which redraws the page, and says whether the page settled:

```ruby
  my_account.wait_until_settled # => true
  my_account.wait_until_settled(timeout: 10)
```

### Driving the browser once logged in

`driver` is the logged-in browser, a `Selenium::WebDriver::Driver`, for whatever WebAccount doesn't do itself: fetching pages behind the login, reading them, or taking screenshots of them.

```ruby
  my_account = MyAccount.new(username: username, password: password)
  my_account.login
  my_account.driver.get('https://mysite.com/members/page')
  my_account.driver.page_source
  my_account.driver.save_screenshot('page.png')
  my_account.shutdown
```

`still_logged_in?` says whether the page now showing still has the logout button, at once rather than after waiting, so that something moving from page to page can tell when the session has ended, and log in again:

```ruby
  my_account.driver.get(url)
  my_account.login unless my_account.still_logged_in?
```

### Overriding the login method to customise logins

```ruby
  require 'webaccount'

  class MyAccount < WebAccount
    def login
      # Put custom login code here.
    end
  end
```

`logon` and `logoff` are other names for `login` and `logout`, and run a sub-class's own where it has them.

### Create new methods for selection and navigation

Prefer `find` over `driver.find_element`: it waits up to `default_find_timeout` for the element, whereas `driver.find_element` raises the moment the element isn't there.

```ruby
  require 'webaccount'

  class MyAccount < WebAccount
    def list_page_link
      find(id: 'list')
    end

    def list_page
      login unless logged_in?
      list_page_link.click
    end
  end

  my_account = MyAccount.new(username: username, password: password)
  my_account.list_page
```

### Waiting for downloads

`wait_for_download` returns the name of the newest file with the given extension (`csv` by default) to appear in `download_directory` since the time given. It waits up to `default_download_timeout` for one, and raises `Selenium::WebDriver::Error::TimeoutError` if none appears. A file only counts once the browser has finished it. Chrome writes `<name>.crdownload` and renames it when it's done. Firefox creates an empty `<name>` straight away and writes into `<stem>.<random>.<extensions>.part` beside it, where the stem is the name up to its first dot.

```ruby
  class MyAccount < WebAccount
    def download_statement
      clicked_at = Time.now
      click(id: 'download')
      wait_for_download(since: clicked_at)
    end
  end
```

### Page helpers

These are private, for use in a sub-class:

| Method | Does |
| --- | --- |
| `click(selector)` | Finds the element afresh on each attempt of `driver.attempt`, so an element replaced by a redrawn page is retried. If the element isn't displayed, for instance a link in a closed menu, it's clicked by JavaScript. |
| `stale?(element)` | Whether the element has gone from the page, for waiting out a page being redrawn. |
| `wait_for(selector)` | Waits up to `default_wait_timeout` for any displayed match. |
| `validate_args(args)` | Raises `ArgumentError` naming every key of `args` whose value is nil, as `username, password are missing.` |
| `set_value(element, value)` | Sets the value by JavaScript, so that a date picker or the like doesn't open, and then dispatches a bubbling change event. |

### Diagnosing a page

`page_outline`, `login_page_selectors`, and `watch_elements` are for finding out what a page has, such as after a site changes its login page. They're in `WebAccount::Diagnostics`, which `require 'webaccount'` doesn't add to the driver. `require 'webaccount-diagnostics'` requires WebAccount and adds them to every driver:

```ruby
  require 'webaccount-diagnostics'
```

Or, to add them to one driver alone:

```ruby
  require 'webaccount'

  my_account.driver.extend(WebAccount::Diagnostics)
```

`page_outline` describes the page showing: its path, and its inputs, buttons, displayed alerts and iframes. It gives each input's type, name, id and autocomplete, never what's in it; each button's type, name, id, class and text; and each iframe's host alone. An alert is an element with the alert role, or whose class names an error or a toast.

```ruby
  require 'webaccount-diagnostics'

  my_account = MyAccount.new(username: username, password: password)
  my_account.driver.get('https://mysite.com/login')
  my_account.driver.page_outline
  # => {
  #   path: '/login',
  #   inputs: [{type: 'email', name: 'email', id: nil, autocomplete: 'username', displayed: true, enabled: true}, ...],
  #   buttons: [{type: 'submit', name: nil, id: 'sign-in', class: 'btn', text: 'Log in', displayed: true, enabled: false}],
  #   alerts: [],
  #   iframes: ['www.google.com']
  # }
```

`login_page_selectors`, on a login page, gives the values of a sub-class's `PAGE_SELECTORS` which the page can show: its URL, without the query or fragment, and the selectors of the username and password fields and the submit button.

```ruby
  my_account.driver.get('https://mysite.com/login')
  my_account.driver.login_page_selectors
  # => {
  #   login_page_url: 'https://mysite.com/login',
  #   login_page_username_field_selector: {name: 'email'},
  #   login_page_password_field_selector: {css: 'input[autocomplete="current-password"]'},
  #   login_page_submit_button_selector: {id: 'sign-in'}
  # }
```

Each field is looked for among those displayed:

1. the username field: one whose autocomplete is username or email, else an email input, else a text input whose name or id has user, email or login in it;
2. the password field: a password input, preferring one whose autocomplete is current-password;
3. the submit button: a button or input of type submit, preferring one which says log in or sign in.

Its selector is the first which picks it out alone among the inputs and buttons, displayed or not: by id, then name, then autocomplete, then type, then a button's text. A value is nil where the page has none. Where several are as likely, or nothing picks out the one, the value is the candidates' outlines, each with its tag, to choose from.

`watch_elements` looks at the elements named, each by a selector, every `interval` (0.1 s by default) for the seconds given. It yields the seconds elapsed, the name and the element's state, first for each element and then each time that changes, and returns the last states. A state says whether the element is present, displayed and enabled, and gives its class and aria-disabled; or says that it went stale while being looked at.

```ruby
  selectors = {submit: {css: 'button[type="submit"]'}, form: {css: 'form'}}
  my_account.driver.watch_elements(selectors, seconds: 8) do |elapsed, name, state|
    puts "#{elapsed.round(2)} #{name}: #{state}"
  end
```


## Contributing

1. Fork it: https://github.com/thoran/webaccount/fork
2. Create your feature branch: `git checkout -b my-new-feature`
3. Commit your changes: `git commit -am 'Add some feature'`
4. Push to the branch: `git push origin my-new-feature`
5. Create a new pull request


## License

MIT
