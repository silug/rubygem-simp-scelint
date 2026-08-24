### 0.9.0 / 2026-12-03
* Report checks that declare the same underlying resource twice
* Report checks whose definition is split across files and disagrees
* Report checks that disagree about the value of the same Puppet class parameter

### 0.8.0 / 2026-11-24
* **BREAKING:** Report an error when a check's `value` is `null`. A `null`
  overrides lower Hiera layers with the parameter's default. Remove the
  check to leave the parameter alone, or use the module's removal value.
* Report a warning when a check's `value` contains a nested `null`
* Add `--allow-revision-drift PATTERN` (repeatable). Two files whose basenames
  both match the same glob may name different revisions of the same DISA rule,
  as when a manual and a SCAP benchmark for one release disagree on rule
  revisions. A file from another release is still reported, as are different
  rules. A pattern that matches no file is reported as a warning.
* Parse `.scelint` lines as a shell would, so quoted arguments work there

### 0.7.0 / 2026-11-02
* **BREAKING:** Report an error when files give a CE `oval-ids` for different
  rules, as happens when two revisions of a benchmark ship together. Remove
  the superseded files.

### 0.6.2 / 2026-11-02
* Report the file and check when data cannot be merged instead of crashing
* Report a `profiles`, `ce` or `checks` section that is not a hash, and a check's
  `settings`, `ces` or remediation section of the wrong type, instead of crashing
* Report a CE's `imported_data` that is not a hash instead of crashing
* Exit with a non-zero status when linting fails with an exception

### 0.6.1 / 2026-08-20
* Support compliance_engine 1.x

### 0.6.0 / 2026-03-11
* Add `.scelint` defaults file support (rspec-style CLI argument defaults)
* Add `--allow-reserved-words` option to skip reserved word checks on parameter names

### 0.5.0 / 2026-03-11
* Validate parameter names
* Fix command-line argument processing

### 0.4.1 / 2026-01-26
* Support compliance_engine 0.2.x
* Test with Ruby 4.0

### 0.4.0 / 2025-08-26
* Updates for recent rubocop and plugins
* Bump minimum required Ruby version to 3.2.0 (oldest version we're testing with)

### 0.3.0 / 2025-01-16
* Use compliance_engine gem for data ingest
* Check that all fact combinations return hiera data
* Add `notes` for info-level log items
* Re-add merged data checks
* Clean up for release

### 0.2.0 / 2024-10-29
* Add --strict option to make warnings fatal
* Warn on legacy facts in confine
* Make check_confine more strict
    - Warn if any confine key is another check key (to catch bad indentation in YAML source)
* Refactor CLI to use thor
* Add quiet/verbose/debug options to the CLI
* Bump minimum required Ruby version to 2.7.0 (oldest version we're testing with)
* Accept 'id' and 'benchmark_version' in profiles
* Fix accidental merge of nested data
* Make missing keys an error only on merged data
* Clarify error messages in `check_settings`
* Update gem email and homepage for move to SIMP org

### 0.1.0 / 2020-11-12
* Initial unreleased version
