# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Scelint::Lint do
  # Each test assumes 3 files, no errors, no warnings, no notes.
  # Exceptions are listed below.
  let(:lint_files) { { '04' => 37, '11' => 2, '15' => 4, '16' => 4, '17' => 4, '18' => 5 } }
  let(:lint_errors) { { '12' => 2, '13' => 4, '15' => 2, '16' => 3, '17' => 1, '18' => 3 } }
  let(:lint_warnings) { { '04' => 17, '13' => 2 } }
  let(:lint_notes) { { '11' => 1, '15' => 1 } }

  test_modules = Dir.glob(File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'test_module_*'))
  test_modules.each do |test_module|
    context "validating #{File.basename(test_module)}" do
      subject(:lint) { described_class.new([test_module]) }

      let(:index) { File.basename(test_module).delete_prefix('test_module_') }

      it 'initializes' do
        expect(lint).to be_instance_of(described_class)
      end

      it 'checks files' do
        expect(lint.files).to be_instance_of(Array)
        pp lint.files if lint.files.count != (lint_files[index] || 3)
        expect(lint.files.count).to eq(lint_files[index] || 3)
      end

      it 'has expected errors' do
        expect(lint.errors).to be_instance_of(Array)
        pp lint.errors if lint.errors.count != (lint_errors[index] || 0)
        expect(lint.errors.count).to eq(lint_errors[index] || 0)
      end

      it 'has expected warnings' do
        expect(lint.warnings).to be_instance_of(Array)
        pp lint.warnings if lint.warnings.count != (lint_warnings[index] || 0)
        expect(lint.warnings.count).to eq(lint_warnings[index] || 0)
      end

      it 'has expected notes' do
        expect(lint.notes).to be_instance_of(Array)
        pp lint.notes if lint.notes.count != (lint_notes[index] || 0)
        expect(lint.notes.count).to eq(lint_notes[index] || 0)
      end
    end
  end

  context 'when the merged-data pass raises' do
    let(:lint) do
      described_class.new([File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'test_module_00')])
    end

    it 'reports the exception against merged data instead of raising' do
      allow(lint).to receive(:check_checks).and_raise(StandardError, 'boom')

      expect { lint.send(:merged_data_lint) }.not_to raise_error
      expect(lint.errors).to include('merged data: boom')
    end
  end

  context 'with CEs that resolve to more than one rule' do
    subject(:lint) do
      described_class.new([File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'test_module_16')])
    end

    it 'reports a CE given different oval-ids by different files' do
      expect(lint.errors).to include(a_string_matching(%r{'16_ce_conflicting': conflicting oval-ids}))
    end

    it 'ignores ids that differ only by a prefix' do
      expect(lint.errors).not_to include(a_string_matching(%r{16_ce_prefixed}))
    end

    it "reports ids where one only ends with the other, without a '_' before it" do
      expect(lint.errors).to include(a_string_matching(%r{'16_ce_suffix_only': conflicting oval-ids}))
    end

    it "ignores ids whose XCCDF namespace is written with ':' instead of '.'" do
      expect(lint.errors).not_to include(a_string_matching(%r{16_ce_colon_namespace}))
    end

    it 'reports a rule whose name only ends with the other rule name' do
      expect(lint.errors).to include(a_string_matching(%r{'16_ce_shorter_name': conflicting oval-ids}))
    end
  end

  context 'with revision drift allowed' do
    def lint_with(index, patterns)
      described_class.new([File.join(File.expand_path('../../fixtures', __dir__), 'modules', "test_module_#{index}")],
                          allow_revision_drift: patterns)
    end

    it 'ignores another revision of the same rule between two files the pattern matches' do
      expect(lint_with('17', ['rel2_*']).errors).to be_empty
    end

    it 'still reports the drift when the pattern matches only one of the files' do
      expect(lint_with('17', ['rel2_manual*']).errors).to include(a_string_matching(%r{'17_ce_revision_drift': conflicting oval-ids}))
    end

    it 'does not pair files matched by different patterns' do
      expect(lint_with('17', ['rel2_manual*', 'rel2_scap*']).errors).to include(a_string_matching(%r{'17_ce_revision_drift': conflicting oval-ids}))
    end

    it 'ignores the drift when any of several patterns matches both files' do
      expect(lint_with('17', ['other_*', 'rel2_*']).errors).to be_empty
    end

    it 'does not match the pattern against CE names' do
      expect(lint_with('17', ['17_ce_*']).errors).to include(a_string_matching(%r{'17_ce_revision_drift': conflicting oval-ids}))
    end

    it 'still reports a superseded release left beside the matching pair' do
      lint = lint_with('18', ['rel2_*'])

      expect(lint.errors.count).to eq(2)
      expect(lint.errors).to all(match(%r{'18_ce_stale_release': conflicting oval-ids.*rel1_scap\.yaml}))
    end

    it 'still reports different rules between two files the pattern matches' do
      lint = lint_with('16', ['ces_*'])

      expect(lint.errors).not_to include(a_string_matching(%r{16_ce_conflicting}))
      expect(lint.errors).to include(a_string_matching(%r{'16_ce_suffix_only': conflicting oval-ids}))
      expect(lint.errors).to include(a_string_matching(%r{'16_ce_shorter_name': conflicting oval-ids}))
    end

    it 'warns about a pattern that matches no file' do
      lint = lint_with('17', ['rel2_*', 'no_such_file*'])

      expect(lint.warnings).to eq(["--allow-revision-drift pattern 'no_such_file*' matches no file"])
    end
  end

  context 'with checks that disagree about a value' do
    subject(:lint) do
      described_class.new([File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'test_module_15')])
    end

    it 'reports a check whose definition is split across files and disagrees' do
      expect(lint.errors).to include(a_string_matching(%r{'15_conflicting_definition': conflicting 'settings/value'}))
    end

    it 'notes a check defined identically in more than one file' do
      expect(lint.notes).to include(a_string_matching(%r{'15_identical_definition': identical definition}))
    end

    it 'reports two checks that write the same parameter differently' do
      expect(lint.errors).to include(a_string_matching(%r{'test_module_15::shared_param/a key'}))
    end

    it 'ignores checks whose confinement cannot overlap' do
      expect(lint.errors).not_to include(a_string_matching(%r{confined_param}))
    end
  end

  context 'with checks that declare the same resource twice' do
    subject(:lint) do
      described_class.new(
        [File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'test_module_19')],
        resource_identity: { 'test_module_19::resources' => ['path'] },
      )
    end

    let(:unconfigured) do
      described_class.new([File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'test_module_19')])
    end

    it 'reports two checks in one profile declaring the same resource' do
      expect(lint.errors).to include(a_string_matching(%r{duplicate resource declared by 'A friendly label'}))
    end

    it 'warns about a duplicate that no profile currently pairs up' do
      expect(lint.warnings).to include(a_string_matching(%r{Latent label one.*does not fail yet}))
    end

    it 'does nothing without a resource identity for the parameter' do
      expect(unconfigured.errors + unconfigured.warnings).to be_empty
    end

    it 'skips data that cannot be merged, which other checks report' do
      broken = described_class.new(
        [File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'broken_module_00')],
        resource_identity: { 'broken_00::param' => ['path'] },
      )

      expect(broken.errors.count).to eq(3)
      expect(broken.warnings).to be_empty
    end
  end

  context 'validating all test modules at once' do
    subject(:lint) { described_class.new(test_modules) }

    let(:total_files) do
      test_modules.sum do |test_module|
        index = File.basename(test_module).delete_prefix('test_module_')
        lint_files[index] || 3
      end
    end
    let(:total_errors) do
      test_modules.sum do |test_module|
        index = File.basename(test_module).delete_prefix('test_module_')
        lint_errors[index] || 0
      end
    end
    let(:total_warnings) do
      test_modules.sum do |test_module|
        index = File.basename(test_module).delete_prefix('test_module_')
        lint_warnings[index] || 0
      end
    end
    let(:total_notes) do
      test_modules.sum do |test_module|
        index = File.basename(test_module).delete_prefix('test_module_')
        lint_notes[index] || 0
      end
    end

    it 'initializes' do
      expect(lint).to be_instance_of(described_class)
    end

    it 'checks files' do
      expect(lint.files).to be_instance_of(Array)
      pp lint.files if lint.files.count != total_files
      expect(lint.files.count).to eq(total_files)
    end

    it 'has expected errors' do
      expect(lint.errors).to be_instance_of(Array)
      pp lint.errors if lint.errors.count != total_errors
      expect(lint.errors.count).to eq(total_errors)
    end

    it 'has expected warnings' do
      expect(lint.warnings).to be_instance_of(Array)
      pp lint.warnings if lint.warnings.count != total_warnings
      expect(lint.warnings.count).to eq(total_warnings)
    end

    it 'has expected notes' do
      pending "The number of notes isn't a simple addition."
      expect(lint.notes).to be_instance_of(Array)
      pp lint.notes if lint.notes.count != total_notes
      expect(lint.notes.count).to eq(total_notes)
    end
  end

  # broken_module_00 contains a check whose value is an array instead of a
  # hash (a `ces` key deleted by mistake, leaving the list directly under
  # the check id).  compliance_engine raises when merging it, which used to
  # abort the entire lint run before any errors were reported.  It is kept
  # out of the test_module_* glob above because merging it poisons Hiera
  # validation for every other module's profiles when linted together.
  context 'validating a module with an unmergeable check' do
    subject(:lint) { described_class.new([broken_module]) }

    let(:broken_module) do
      File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'broken_module_00')
    end

    it 'initializes' do
      expect(lint).to be_instance_of(described_class)
    end

    it 'reports the file and check that are malformed' do
      expect(lint.errors).to include(match(%r{checks\.yaml \(check 'broken_00_check'\): contains something other than a hash}))
    end

    it 'reports the check that cannot be merged' do
      expect(lint.errors).to include(match(%r{\Amerged data: unable to merge check 'broken_00_check'}))
    end

    it 'reports the profile whose Hiera data cannot be rendered' do
      expect(lint.errors).to include(match(%r{\AProfile 'broken_00_profile': unable to render Hiera data}))
    end

    it 'reports nothing else' do
      expect(lint.errors.count).to eq(3)
      expect(lint.warnings).to be_empty
      expect(lint.notes).to be_empty
    end
  end

  # Each of these modules has one malformed shape that used to crash the run,
  # or to be reported only as warnings.  The first pattern is the error that
  # names the offending data; every module must report at least that, and
  # nothing may escape as an exception.
  {
    '01' => [%r{ces\.yaml: 'ce' must be a hash, got Array}],
    '02' => [%r{profile\.yaml: 'profiles' must be a hash, got Array}],
    '03' => [%r{checks\.yaml: 'checks' must be a hash, got Array}],
    '04' => [
      %r{profile\.yaml \(profile 'broken_04_profile'\): contains something other than a hash},
      %r{\AProfile 'broken_04_profile': unable to render Hiera data .* with facts },
    ],
    '05' => [%r{\Amerged data \(check 'broken_05_check'\): settings must be a hash, got String}],
    '06' => [%r{\AProfile 'broken_06_profile': unable to render Hiera data}],
    '07' => [%r{checks\.yaml \(check 'broken_07_check'\): malformed remediation section disabled, expecting an array}],
  }.each do |index, expected_errors|
    context "validating broken_module_#{index}" do
      subject(:lint) { described_class.new([broken_module]) }

      let(:broken_module) do
        File.join(File.expand_path('../../fixtures', __dir__), 'modules', "broken_module_#{index}")
      end

      it 'reports the malformed data' do
        expected_errors.each do |pattern|
          expect(lint.errors).to include(match(pattern))
        end
      end
    end
  end

  context 'validating broken_module_05' do
    subject(:lint) { described_class.new([File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'broken_module_05')]) }

    it 'warns about the file that has a non-hash settings value' do
      expect(lint.warnings).to include(match(%r{checks\.yaml \(check 'broken_05_check'\): settings must be a hash, got String}))
    end
  end

  context 'validating broken_module_06' do
    subject(:lint) { described_class.new([File.join(File.expand_path('../../fixtures', __dir__), 'modules', 'broken_module_06')]) }

    it 'warns about the check that has a non-array ces value' do
      expect(lint.warnings).to include(match(%r{checks\.yaml \(check 'broken_06_check'\): bad ces 'broken_06_ce'}))
    end
  end
end
