# frozen_string_literal: true

require_relative 'spec_helper'

describe DeviceDetector do
  subject { DeviceDetector.new(user_agent) }

  alias_method :client, :subject

  describe 'user agent length limit' do
    let(:limit) { 512 }
    let(:firefox) { 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15) Gecko/20100101 Firefox/78.0' }

    before do
      @previous_limit = DeviceDetector.config.max_user_agent_length
      DeviceDetector.config.max_user_agent_length = limit
    end

    after { DeviceDetector.config.max_user_agent_length = @previous_limit }

    it 'accepts nil and empty user agents' do
      value(DeviceDetector.new(nil).user_agent).must_be_nil
      value(DeviceDetector.new('').user_agent).must_equal ''
    end

    it 'keeps a browser signature that ends exactly at the limit' do
      user_agent = ('x' * (limit - firefox.length)) + firefox
      detector = DeviceDetector.new(user_agent)

      value(detector.user_agent).must_equal user_agent
      value(detector.name).must_equal 'Firefox'
    end

    it 'ignores a browser signature beyond the limit' do
      prefix = 'x' * limit
      detector = DeviceDetector.new(prefix + firefox)

      value(detector.user_agent).must_equal prefix
      value(detector.name).must_be_nil
      value(detector.os_name).must_be_nil
    end

    it 'detects the browser, OS and device from the prefix of a long user agent' do
      user_agent = firefox.ljust(8_000, ' Linux;')
      detector = DeviceDetector.new(user_agent)

      value(detector.user_agent).must_equal user_agent[0, limit]
      value(detector.name).must_equal 'Firefox'
      value(detector.os_name).must_equal 'Mac'
      value(detector.device_type).must_equal 'desktop'
      value(user_agent.length).must_equal 8_000
    end

    it 'detects a bot from the prefix of a long user agent' do
      bot = 'Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)'
      detector = DeviceDetector.new(bot.ljust(8_000, ' Linux;'))

      value(detector.bot?).must_equal true
      value(detector.bot_name).must_equal 'Googlebot'
    end

    it 'truncates a UTF-8 user agent on a character boundary' do
      prefix = firefox.ljust(limit - 1)
      detector = DeviceDetector.new(prefix + 'éé')

      value(detector.user_agent).must_equal prefix + 'é'
      value(detector.name).must_equal 'Firefox'
    end

    it 'replaces an invalid byte when truncating a binary user agent' do
      prefix = firefox.ljust(limit - 1)
      detector = DeviceDetector.new((prefix + 'é').b)

      value(detector.user_agent).must_equal prefix + "\uFFFD"
      value(detector.name).must_equal 'Firefox'
    end

    it 'uses client hints with a truncated user agent' do
      headers = { 'Sec-CH-UA-Platform' => 'Windows' }
      detector = DeviceDetector.new('x' * (limit + 1), headers)

      value(detector.os_name).must_equal 'Windows'
    end

    describe 'without a configured limit' do
      let(:limit) { nil }

      it 'keeps the full user agent' do
        user_agent = ('x' * 512) + firefox
        detector = DeviceDetector.new(user_agent)

        value(detector.user_agent).must_equal user_agent
        value(detector.name).must_equal 'Firefox'
      end
    end
  end

  describe 'known user agent' do
    describe 'desktop chrome browser' do
      let(:user_agent) do
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_8_5) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/30.0.1599.69'
      end

      describe '#name' do
        it 'returns the name' do
          value(client.name).must_equal 'Chrome'
        end
      end

      describe '#full_version' do
        it 'returns the full version' do
          value(client.full_version).must_equal '30.0.1599.69'
        end
      end

      describe '#os_family' do
        it 'returns the operating system name' do
          value(client.os_family).must_equal 'Mac'
        end
      end

      describe '#os_name' do
        it 'returns the operating system name' do
          value(client.os_name).must_equal 'Mac'
        end
      end

      describe '#os_full_version' do
        it 'returns the operating system full version' do
          value(client.os_full_version).must_equal '10.8.5'
        end
      end

      describe '#known?' do
        it 'returns true' do
          value(client.known?).must_equal true
        end
      end

      describe '#bot?' do
        it 'returns false' do
          value(client.bot?).must_equal false
        end
      end

      describe '#bot_name' do
        it 'returns nil' do
          value(client.bot_name).must_be_nil
        end
      end
    end

    describe 'ubuntu linux' do
      let(:user_agent) do
        'Mozilla/5.0 (X11; Ubuntu; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/60.0.3112.101 Safari/537.36'
      end

      describe '#os_family' do
        it 'returns the operating system name' do
          value(client.os_family).must_equal 'GNU/Linux'
        end
      end

      describe '#os_name' do
        it 'returns the operating system name' do
          value(client.os_name).must_equal 'Ubuntu'
        end
      end
    end

    describe 'firefox mobile phone' do
      let(:user_agent) { 'Mozilla/5.0 (Android 7.0; Mobile; rv:53.0) Gecko/53.0 Firefox/53.0' }

      it 'detects smartphone' do
        value(client.device_type).must_equal 'smartphone'
      end
    end

    describe 'firefox mobile tablet' do
      let(:user_agent) { 'Mozilla/5.0 (Android 6.0.1; Tablet; rv:47.0) Gecko/47.0 Firefox/47.0' }

      it 'detects tablet' do
        value(client.device_type).must_equal 'tablet'
      end
    end
  end

  describe 'unknown user agent' do
    let(:user_agent) { 'garbage123' }

    describe '#name' do
      it 'returns nil' do
        value(client.name).must_be_nil
      end
    end

    describe '#full_version' do
      it 'returns nil' do
        value(client.full_version).must_be_nil
      end
    end

    describe '#os_name' do
      it 'returns nil' do
        value(client.os_name).must_be_nil
      end
    end

    describe '#os_full_version' do
      it 'returns nil' do
        value(client.os_full_version).must_be_nil
      end
    end

    describe '#known?' do
      it 'returns false' do
        value(client.known?).must_equal false
      end
    end

    describe '#bot?' do
      it 'returns false' do
        value(client.bot?).must_equal false
      end
    end

    describe '#bot_name' do
      it 'returns nil' do
        value(client.bot_name).must_be_nil
      end
    end
  end

  describe 'user agent is nil' do
    let(:user_agent) { nil }

    describe '#name' do
      it 'returns nil' do
        value(client.name).must_be_nil
      end
    end

    describe '#full_version' do
      it 'returns nil' do
        value(client.full_version).must_be_nil
      end
    end

    describe '#os_name' do
      it 'returns nil' do
        value(client.os_name).must_be_nil
      end
    end

    describe '#os_full_version' do
      it 'returns nil' do
        value(client.os_full_version).must_be_nil
      end
    end

    describe '#known?' do
      it 'returns false' do
        value(client.known?).must_equal false
      end
    end

    describe '#bot?' do
      it 'returns false' do
        value(client.bot?).must_equal false
      end
    end

    describe '#bot_name' do
      it 'returns nil' do
        value(client.bot_name).must_be_nil
      end
    end
  end

  describe 'wrongly encoded user agent' do
    let(:user_agent) { 'Mon User-Agent personnalisé'.dup.force_encoding('ASCII-8BIT') }

    describe '#name' do
      it 'returns nil' do
        value(client.name).must_be_nil
      end
    end

    describe '#full_version' do
      it 'returns nil' do
        value(client.full_version).must_be_nil
      end
    end

    describe '#os_name' do
      it 'returns nil' do
        value(client.os_name).must_be_nil
      end
    end

    describe '#os_full_version' do
      it 'returns nil' do
        value(client.os_full_version).must_be_nil
      end
    end

    describe '#known?' do
      it 'returns false' do
        value(client.known?).must_equal false
      end
    end

    describe '#bot?' do
      it 'returns false' do
        value(client.bot?).must_equal false
      end
    end

    describe '#bot_name' do
      it 'returns nil' do
        value(client.bot_name).must_be_nil
      end
    end
  end

  describe 'bot' do
    let(:user_agent) { 'Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)' }

    describe '#name' do
      it 'returns nil' do
        value(client.name).must_be_nil
      end
    end

    describe '#full_version' do
      it 'returns nil' do
        value(client.full_version).must_be_nil
      end
    end

    describe '#os_name' do
      it 'returns nil' do
        value(client.os_name).must_be_nil
      end
    end

    describe '#os_full_version' do
      it 'returns nil' do
        value(client.os_full_version).must_be_nil
      end
    end

    describe '#known?' do
      it 'returns false' do
        value(client.known?).must_equal false
      end
    end

    describe '#bot?' do
      it 'returns true' do
        value(client.bot?).must_equal true
      end
    end

    describe '#bot_name' do
      it 'returns the name of the bot' do
        value(client.bot_name).must_equal 'Googlebot'
      end
    end
  end
end
