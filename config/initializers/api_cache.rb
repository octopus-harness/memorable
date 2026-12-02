ActiveSupport.on_load(:active_storage_attachment) do
  after_commit -> { ApiCache.invalidate! if record_type == "Memory" }
end
