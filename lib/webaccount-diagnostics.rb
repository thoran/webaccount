# webaccount-diagnostics.rb

require_relative './webaccount'

Selenium::WebDriver::Driver.include(WebAccount::Diagnostics)
