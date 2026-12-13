# WebAccount/Diagnostics.rb
# WebAccount::Diagnostics

require 'uri'

class WebAccount
  module Diagnostics
    ALERT_SELECTOR = '[role="alert"], [class*="error"], [class*="toast"]'
    USERNAME_PATTERN = /user|email|login/i
    LOGIN_TEXT_PATTERN = /log\s*in|sign\s*in/i

    def page_outline
      {
        path: URI(current_url).path,
        inputs: find_elements(:css, 'input').map{|input| input_outline(input)},
        buttons: find_elements(:css, 'button').map{|button| button_outline(button)},
        alerts: displayed_alerts.map{|alert| alert_outline(alert)},
        iframes: find_elements(:css, 'iframe').map{|iframe| host_of(iframe.attribute('src'))}
      }
    end

    def login_page_selectors
      controls = controls_of(page_outline)
      {
        login_page_url: url_without_query(current_url),
        login_page_username_field_selector: chosen_selector(username_candidates(controls), controls),
        login_page_password_field_selector: chosen_selector(password_candidates(controls), controls),
        login_page_submit_button_selector: chosen_selector(submit_candidates(controls), controls)
      }
    end

    def watch_elements(selectors, seconds:, interval: 0.1)
      started_at = monotonic_now
      states = {}
      while (elapsed = monotonic_now - started_at) < seconds
        selectors.each do |name, selector|
          state = element_state(selector)
          next if states[name] == state
          states[name] = state
          yield(elapsed, name, state) if block_given?
        end
        sleep interval
      end
      states
    end

    private

    def input_outline(input)
      {
        type: input.attribute('type'),
        name: input.attribute('name'),
        id: input.attribute('id'),
        autocomplete: input.attribute('autocomplete'),
        displayed: input.displayed?,
        enabled: input.enabled?
      }
    end

    def button_outline(button)
      {
        type: button.attribute('type'),
        name: button.attribute('name'),
        id: button.attribute('id'),
        class: button.attribute('class'),
        text: button.text.strip,
        displayed: button.displayed?,
        enabled: button.enabled?
      }
    end

    def displayed_alerts
      find_elements(:css, ALERT_SELECTOR).select(&:displayed?)
    end

    def alert_outline(alert)
      {tag: alert.tag_name, text: alert.text.strip}
    end

    def host_of(url)
      URI(url.to_s).host
    rescue URI::InvalidURIError
      nil
    end

    def controls_of(outline)
      outline[:inputs].map{|input| input.merge(tag: 'input')} + outline[:buttons].map{|button| button.merge(tag: 'button')}
    end

    def url_without_query(url)
      uri = URI(url)
      uri.query = nil
      uri.fragment = nil
      uri.to_s
    end

    def username_candidates(controls)
      fields = displayed_inputs(controls)
      [
        fields.select{|field| (autocomplete_tokens(field) & %w{username email}).any?},
        fields.select{|field| field[:type] == 'email'},
        fields.select{|field| field[:type] == 'text' && "#{field[:name]} #{field[:id]}".match?(USERNAME_PATTERN)}
      ].find(&:any?) || []
    end

    def password_candidates(controls)
      fields = displayed_inputs(controls).select{|field| field[:type] == 'password'}
      narrowed(fields){|field| autocomplete_tokens(field).include?('current-password')}
    end

    def submit_candidates(controls)
      submits = controls.select{|control| control[:displayed] && control[:type] == 'submit'}
      narrowed(submits){|submit| submit[:text].to_s.match?(LOGIN_TEXT_PATTERN)}
    end

    def displayed_inputs(controls)
      controls.select{|control| control[:tag] == 'input' && control[:displayed]}
    end

    def autocomplete_tokens(field)
      field[:autocomplete].to_s.split
    end

    def narrowed(candidates)
      preferred = candidates.select{|candidate| yield candidate}
      preferred.empty? ? candidates : preferred
    end

    def chosen_selector(candidates, controls)
      return if candidates.empty?
      (candidates.one? && unique_selector(candidates.first, controls)) || candidates
    end

    def unique_selector(control, controls)
      selector_options(control).find{|attribute, _selector| unique?(control, attribute, controls)}&.last
    end

    def selector_options(control)
      [
        [:id, {id: control[:id]}],
        [:name, {name: control[:name]}],
        [:autocomplete, {css: %Q{#{control[:tag]}[autocomplete="#{control[:autocomplete]}"]}}],
        [:type, {css: %Q{#{control[:tag]}[type="#{control[:type]}"]}}],
        [:text, {xpath: %Q{//#{control[:tag]}[normalize-space()="#{control[:text]}"]}}]
      ]
    end

    def unique?(control, attribute, controls)
      value = control[attribute]
      return false if value.nil? || value.empty? || value.include?('"')
      pool = %i{id name}.include?(attribute) ? controls : controls.select{|other| other[:tag] == control[:tag]}
      pool.count{|other| other[attribute] == value} == 1
    end

    def element_state(selector)
      element = find_elements(selector).first
      element ? state_of(element) : {present: false}
    rescue ::Selenium::WebDriver::Error::StaleElementReferenceError
      {stale: true}
    end

    def state_of(element)
      {
        present: true,
        displayed: element.displayed?,
        enabled: element.enabled?,
        class: element.attribute('class'),
        aria_disabled: element.attribute('aria-disabled')
      }
    end

    def monotonic_now
      Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
