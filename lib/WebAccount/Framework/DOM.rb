# WebAccount/Framework/DOM.rb
# WebAccount::Framework::DOM

class WebAccount
  module Framework
    class DOM
      # The observer is put on the page by the first check, so as the first check is never settled unless quiet_period is 0.
      SETTLED_SCRIPT = <<~JS
        if (typeof window.webAccountLastChange !== 'number') {
          window.webAccountLastChange = performance.now();
          new MutationObserver(function(){window.webAccountLastChange = performance.now();})
            .observe(document, {subtree: true, childList: true, attributes: true, characterData: true});
        }
        return performance.now() - window.webAccountLastChange >= arguments[0];
      JS

      attr_accessor :quiet_period

      def present?(_driver)
        true
      end

      def settled?(driver)
        driver.execute_script(SETTLED_SCRIPT, quiet_period * 1000) == true
      end

      private

      def initialize(quiet_period: 0.5)
        @quiet_period = quiet_period
      end
    end
  end
end
