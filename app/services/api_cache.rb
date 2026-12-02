require "securerandom"

module ApiCache
  GENERATION_KEY = "api/v1/generation"
  DEFAULT_TTL = 10.days

  module_function

  def enabled?
    if ENV.key?("API_CACHE") && !ENV["API_CACHE"].empty?
      return ActiveModel::Type::Boolean.new.cast(ENV["API_CACHE"])
    end

    !Rails.env.test?
  end

  def fetch(key, expires_in: DEFAULT_TTL)
    return [ yield, :bypass ] unless enabled?

    full_key = "api/v1/#{generation}/#{key}"
    cached = Rails.cache.read(full_key)
    return [ cached, :hit ] unless cached.nil?

    value = yield
    Rails.cache.write(full_key, value, expires_in: expires_in)
    [ value, :miss ]
  end

  def invalidate!
    Rails.cache.write(GENERATION_KEY, SecureRandom.hex(8))
  end

  def generation
    Rails.cache.fetch(GENERATION_KEY) { SecureRandom.hex(8) }
  end
end
