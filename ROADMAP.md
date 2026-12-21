# Roadmap

Jobs decided upon are in TODO, and what is undecided goes in PROPOSED.md, which has nothing yet.

## 1.0

WebAccount is 1.0 once what a sub-class relies on is settled and written down.

1. The sub-class contract. A sub-class relies on `PAGE_SELECTORS`, on overriding `login`, and on private methods it calls or overrides, such as `default_driver_options`, `default_wait_timeout`, `find`, `click`, and `wait_for_download`. These are named in the README, and kept from breaking.
2. Readers to match the setters. `download_directory` has a public reader, `browser` and `driver_options` private ones which fill in their defaults, and the rest none. The browser options have a consistent set of readers, or a reason not to.
3. The newest parts settled. Diagnostics and waiting for the page to settle are recent. Their shape is settled once sub-classes have used them unchanged for a while.
