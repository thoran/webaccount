# WebAccount/Framework/Angular.rb
# WebAccount::Framework::Angular

class WebAccount
  module Framework
    module Angular
      PRESENT_SCRIPT = <<~JS
        return typeof window.getAllAngularTestabilities === 'function' && window.getAllAngularTestabilities().length > 0;
      JS

      SETTLED_SCRIPT = <<~JS
        return typeof window.getAllAngularTestabilities === 'function' && window.getAllAngularTestabilities().every(function(testability){return testability.isStable();});
      JS

      def self.present?(driver)
        driver.execute_script(PRESENT_SCRIPT) == true
      end

      def self.settled?(driver)
        driver.execute_script(SETTLED_SCRIPT) == true
      end
    end
  end
end
