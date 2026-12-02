require "test_helper"

class Api::V1::ApiCacheTest < ActionDispatch::IntegrationTest
  setup do
    @original_cache = Rails.cache
    @original_env_present = ENV.key?("API_CACHE")
    @original_env_value = ENV["API_CACHE"]

    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    ENV["API_CACHE"] = "true"

    @memory = Memory.create!(title: "Cached Memory", body: "# Initial body", pinned: true, pinned_position: 1)
  end

  teardown do
    Rails.cache = @original_cache
    if @original_env_present
      ENV["API_CACHE"] = @original_env_value
    else
      ENV.delete("API_CACHE")
    end
  end

  test "caches CRUD, stats, and attachments GET endpoints and returns HIT on repeat requests" do
    endpoints = [
      api_v1_memories_url,
      api_v1_memory_url(@memory),
      api_v1_stats_url,
      attachments_api_v1_memory_url(@memory)
    ]

    endpoints.each do |url|
      get url, as: :json
      assert_response :success
      assert_equal "MISS", response.headers["X-Api-Cache"], "Expected MISS for first GET #{url}"
      first_body = response.body

      get url, as: :json
      assert_response :success
      assert_equal "HIT", response.headers["X-Api-Cache"], "Expected HIT for second GET #{url}"
      assert_equal first_body, response.body
    end
  end

  test "bypasses cache on memories index when q is present" do
    get api_v1_memories_url, params: { q: "Cached" }, as: :json
    assert_response :success
    assert_equal "BYPASS", response.headers["X-Api-Cache"]

    get api_v1_memories_url, params: { q: "Cached" }, as: :json
    assert_response :success
    assert_equal "BYPASS", response.headers["X-Api-Cache"]
  end

  test "does not cache search or neighbors endpoints" do
    get api_v1_search_url, params: { q: "Cached", mode: "keyword" }, as: :json
    assert_response :success
    assert_nil response.headers["X-Api-Cache"]

    get neighbors_api_v1_memory_url(@memory), as: :json
    assert_response :unprocessable_entity
    assert_nil response.headers["X-Api-Cache"]
  end

  test "invalidates cache when memory is updated" do
    get api_v1_memories_url, as: :json
    assert_equal "MISS", response.headers["X-Api-Cache"]

    get api_v1_memories_url, as: :json
    assert_equal "HIT", response.headers["X-Api-Cache"]

    @memory.update!(title: "Renamed Memory")

    get api_v1_memories_url, as: :json
    assert_equal "MISS", response.headers["X-Api-Cache"]
    assert_includes response.body, "Renamed Memory"
  end

  test "invalidates cache on reorder_pinned" do
    second = Memory.create!(title: "Second Pinned", body: "Body", pinned: true, pinned_position: 2)

    get api_v1_memories_url, params: { pinned: "true" }, as: :json
    assert_equal "MISS", response.headers["X-Api-Cache"]

    get api_v1_memories_url, params: { pinned: "true" }, as: :json
    assert_equal "HIT", response.headers["X-Api-Cache"]

    patch reorder_pinned_api_v1_memories_url, params: { memory_ids: [ second.id, @memory.id ] }, as: :json
    assert_response :success

    get api_v1_memories_url, params: { pinned: "true" }, as: :json
    assert_equal "MISS", response.headers["X-Api-Cache"]
    ids = JSON.parse(response.body)["memories"].map { |m| m["id"] }
    assert_equal [ second.id, @memory.id ], ids
  end

  test "invalidates cache when attachment is added or purged" do
    get attachments_api_v1_memory_url(@memory), as: :json
    assert_equal "MISS", response.headers["X-Api-Cache"]

    get attachments_api_v1_memory_url(@memory), as: :json
    assert_equal "HIT", response.headers["X-Api-Cache"]

    file = Rack::Test::UploadedFile.new(StringIO.new("hello"), "text/plain", original_filename: "note.txt")
    post attachments_api_v1_memory_url(@memory), params: { files: [ file ] }
    assert_response :created

    get attachments_api_v1_memory_url(@memory), as: :json
    assert_equal "MISS", response.headers["X-Api-Cache"]
    assert_equal 1, JSON.parse(response.body)["attachments"].size

    attachment_id = JSON.parse(response.body)["attachments"].first["id"]
    delete "/api/v1/memories/#{@memory.id}/attachments/#{attachment_id}", as: :json
    assert_response :success

    get attachments_api_v1_memory_url(@memory), as: :json
    assert_equal "MISS", response.headers["X-Api-Cache"]
    assert_equal 0, JSON.parse(response.body)["attachments"].size
  end

  test "bypasses cache when API_CACHE is false" do
    ENV["API_CACHE"] = "false"

    get api_v1_stats_url, as: :json
    assert_response :success
    assert_equal "BYPASS", response.headers["X-Api-Cache"]

    get api_v1_stats_url, as: :json
    assert_response :success
    assert_equal "BYPASS", response.headers["X-Api-Cache"]
  end
end
