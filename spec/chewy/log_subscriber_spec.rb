require 'spec_helper'

describe Chewy::LogSubscriber do
  let(:output) { StringIO.new }
  let(:request) { {body: {query: {match_all: {}}}} }

  around do |example|
    previous_logger = Chewy.logger
    previous_colorize_logging = ActiveSupport::LogSubscriber.colorize_logging
    Chewy.logger = Logger.new(output)
    ActiveSupport::LogSubscriber.colorize_logging = true

    example.run
  ensure
    Chewy.logger = previous_logger
    ActiveSupport::LogSubscriber.colorize_logging = previous_colorize_logging
  end

  def instrument(payload)
    ActiveSupport::Notifications.instrument('search_query.chewy', payload)
  end

  specify 'logs the action in bold green, followed by the request' do
    instrument(index: 'cities', request: request)
    expect(output.string).to match(/\e\[1m\e\[32mcities Search \(.+ms\)\e\[0m .*match_all/)
  end

  specify 'logs nothing without a request' do
    instrument(index: 'cities', request: {})
    expect(output.string).to be_empty
  end
end
