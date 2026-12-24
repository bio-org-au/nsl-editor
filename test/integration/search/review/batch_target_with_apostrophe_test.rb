# frozen_string_literal: true

#   Copyright 2026 Australian National Botanic Gardens
#   This file is part of the NSL Editor.
#   Licensed under the Apache License, Version 2.0

require "test_helper"

# A reviewer picks the batch to search from the search target dropdown. In
# NSL-6105 a reviewer of two batches couldn't switch to one named
# "Anna's test batch": the browser code built a jQuery selector from the
# name and the apostrophe broke it, so the page reloaded on the first batch.
#
# That part was browser JavaScript, which these tests can't run. They cover
# what the page and the server do for such a name: the dropdown lists it,
# a search targeting it is scoped to that batch, and its examples load.
class SearchReviewBatchTargetWithApostropheTest < ActionDispatch::IntegrationTest
  BATCH_NAME = "Anna's test batch"
  EXAMPLES_ID = "loader-name-search-examples-for-dynamic-target-Anna's-test-batch"
  REVIEW_MODE = { view_mode: ViewMode::REVIEW, view_mode_set_by_user: true }.freeze

  setup do
    @was_batch_loader_aware = Rails.configuration.try(:batch_loader_aware)
    Rails.configuration.batch_loader_aware = true
    reviewer = users(:reviewer_one)
    batch = Loader::Batch.create!(name: BATCH_NAME, description: "Batch with an apostrophe",
                                  use_sort_key_for_ordering: false,
                                  created_by: "tester", updated_by: "tester")
    review = Loader::Batch::Review.create!(name: "WG Review", loader_batch: batch,
                                           created_by: "tester", updated_by: "tester")
    Loader::Batch::Reviewer.create!(user: reviewer, batch_review: review,
                                    batch_review_role: loader_batch_batch_review_roles(:name_reviewer),
                                    active: true, created_by: "tester", updated_by: "tester")
    Loader::Name.create!(seq: 0, record_type: "accepted", loader_batch: batch,
                         simple_name: "Acacia apostrophica", simple_name_as_loaded: "Acacia apostrophica",
                         full_name: "Acacia apostrophica Test", family: "Fabaceae", rank: "species",
                         created_by: "tester", updated_by: "tester")
  end

  teardown do
    Rails.configuration.batch_loader_aware = @was_batch_loader_aware
  end

  test "target dropdown lists both of the reviewer's batches" do
    targets = fetch("/").css("ul#search-target-list li a")

    assert_includes targets.map { |a| a.text.strip }, BATCH_NAME
    assert_includes targets.map { |a| a.text.strip }, "Batch Two"
    assert_equal EXAMPLES_ID, targets.find { |a| a.text.strip == BATCH_NAME }["data-examples"]
  end

  test "searching the batch whose name has an apostrophe finds only its names" do
    body = fetch(search_path, query_target: BATCH_NAME, query_string: "*").text

    assert_includes body, "Acacia apostrophica"
    assert_not_includes body, "Banksia spinulosa", "Batch Two's name should not be in the results"
  end

  test "examples for the batch whose name has an apostrophe load" do
    sign_in_as_reviewer do
      get "/search/help/#{ERB::Util.url_encode(EXAMPLES_ID)}"
    end

    assert_response :success
    assert_includes response.body, "#{ERB::Util.html_escape(BATCH_NAME)} search examples"
  end

  private

  def fetch(path, params = {})
    sign_in_as_reviewer { get path, params: params }
    assert_response :success
    Nokogiri::HTML5(response.body)
  end

  def sign_in_as_reviewer(&)
    sign_in_as_fake_user(username: "rev1", full_name: "Reviewer One",
                         groups: [ "login", "batch-reviewer" ], extra_session: REVIEW_MODE, &)
  end
end
