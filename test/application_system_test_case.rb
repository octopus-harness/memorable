require "test_helper"
require "selenium-webdriver"
require "capybara/selenium/driver_specializations/chrome_driver"

# Work around Chrome/Selenium CDP errors during Capybara's session reset in CI.
module ChromeDriverResetWorkaround
  def reset!
    super
  rescue Selenium::WebDriver::Error::WebDriverError
    begin
      @browser&.manage&.delete_all_cookies
    rescue Selenium::WebDriver::Error::WebDriverError
      nil
    end
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeDriverResetWorkaround)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  teardown do
    page.driver.browser.manage.window.resize_to(1400, 1400) rescue nil
    page.execute_script("localStorage.clear(); sessionStorage.clear();") rescue nil
  end
end
