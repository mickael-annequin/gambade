require "test_helper"
require "rake"

class WalksTasksTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("walks:fill_preview_tracks")
  end

  teardown do
    ENV.delete("APPLY")
  end

  test "fill_preview_tracks only shows what it would do without APPLY=1" do
    output = run_fill_preview_tracks
    assert_match "1 balade(s) sans tracé de miniature.", output
    assert_match "Rien n'a été modifié", output
    assert_nil walks(:evening).reload.preview_track
  end

  test "fill_preview_tracks saves only the small track, and does nothing more the second time" do
    walk = walks(:evening)
    before = walk.attributes.except("preview_track")
    points = walk.track_points.order(:id).pluck(:id, :latitude, :longitude, :recorded_at)
    ENV["APPLY"] = "1"

    assert_match "Tracés enregistrés.", run_fill_preview_tracks
    walk.reload
    assert_equal GpsTrack.simplified_track(walk.track_points.to_a), walk.preview_track
    assert_equal before, walk.attributes.except("preview_track") # distance, updated_at… unchanged
    assert_equal points, walk.track_points.order(:id).pluck(:id, :latitude, :longitude, :recorded_at)
    assert_nil walks(:morning).reload.preview_track # walks entered by hand have no track

    assert_match "0 balade(s) sans tracé de miniature.", run_fill_preview_tracks
  end

  test "fill_map_tracks only shows what it would do without APPLY=1" do
    output = run_task("walks:fill_map_tracks")
    assert_match "1 balade(s) sans tracé de carte globale.", output
    assert_match "Rien n'a été modifié", output
    assert_nil walks(:evening).reload.map_track
  end

  test "fill_map_tracks saves only the two map columns, and does nothing more the second time" do
    walk = walks(:evening)
    before = walk.attributes.except("map_track", "map_squares")
    points = walk.track_points.order(:id).pluck(:id, :latitude, :longitude, :recorded_at)
    ENV["APPLY"] = "1"

    travel 1.day do
      assert_match "Tracés enregistrés.", run_task("walks:fill_map_tracks")
    end
    walk.reload
    assert_equal Walk.map_columns(walk.track_points.in_order.to_a).stringify_keys, walk.attributes.slice("map_track", "map_squares")
    assert_equal before, walk.attributes.except("map_track", "map_squares") # distance, updated_at… unchanged
    assert_equal points, walk.track_points.order(:id).pluck(:id, :latitude, :longitude, :recorded_at)
    assert_nil walks(:morning).reload.map_track # walks entered by hand have no track

    assert_match "0 balade(s) sans tracé de carte globale.", run_task("walks:fill_map_tracks")
  end

  private

  def run_fill_preview_tracks
    run_task("walks:fill_preview_tracks")
  end

  def run_task(name)
    task = Rake::Task[name]
    task.reenable # a Rake task runs only once otherwise
    capture_io { task.invoke }.first
  end
end
