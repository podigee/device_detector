# frozen_string_literal: true

require_relative '../spec_helper'

describe DeviceDetector::ClientHint do
  describe '#browser_list' do
    %w[Sec-CH-UA Sec-CH-UA-Full-Version-List].each do |header|
      it "accepts optional whitespace around commas in #{header}" do
        [',', ', ', ",\t", " \t,  "].each do |separator|
          brands = ['"Chromium";v="122"', '"Google Chrome";v="123"']
          headers = { header => brands.join(separator) }
          hint = DeviceDetector::ClientHint.new(headers)

          value(hint.browser_list.map(&:to_a)).must_equal [%w[Chromium 122], %w[Chrome 123]]
        end
      end
    end

    it 'still accepts an unquoted list' do
      headers = { 'Sec-CH-UA' => 'Chromium;v=122, Chrome;v=123' }
      hint = DeviceDetector::ClientHint.new(headers)

      value(hint.browser_list.map(&:to_a)).must_equal [%w[Chromium 122], %w[Chrome 123]]
    end

    it 'handles the mixed quoting used in Edge client hints' do
      headers = { 'Sec-CH-UA' => 'Microsoft Edge;v="86","Chromium";v="86"' }
      hint = DeviceDetector::ClientHint.new(headers)

      value(hint.browser_list.map(&:name)).must_equal ['Microsoft Edge', 'Chromium']
    end

    it 'keeps commas inside a quoted brand' do
      headers = { 'Sec-CH-UA' => '"Unknown,Chrome";v="99","Chrome,";v="99","Opera";v="84"' }
      hint = DeviceDetector::ClientHint.new(headers)

      value(hint.browser_list.map(&:to_a)).must_equal [%w[Opera 84]]
    end
  end
end
