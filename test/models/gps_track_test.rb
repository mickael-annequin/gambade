require "test_helper"

class GpsTrackTest < ActiveSupport::TestCase
  test "measures the distance along GPS points" do
    points = [ { latitude: 48.4206, longitude: 1.5012, recorded_at: "2026-10-01T08:00:00Z" },
               { latitude: 48.4296, longitude: 1.5012, recorded_at: "2026-10-01T08:10:00Z" },
               { latitude: 48.4206, longitude: 1.5012, recorded_at: "2026-10-01T08:20:00Z" } ]
    assert_in_delta 2002, GpsTrack.distance_along(points), 2
  end

  # Walking 111 m north in 1 min 40 s, one point every 5 s, each one 7 m left or right of the path.
  test "does not count the GPS zigzag as walked distance" do
    start = Time.zone.parse("2026-10-01 08:00")
    points = (0..20).map do |i|
      { latitude: 48.42 + i * 0.00005, longitude: 1.5 + (i.even? ? 0.0001 : -0.0001), recorded_at: start + (i * 5).seconds }
    end
    assert_operator GpsTrack.distance_along(points), :<, 125
    assert_operator points.each_cons(2).sum { |from, to| GpsTrack.distance_between(from, to) }, :>, 300
  end

  test "smooths the GPS zigzag on the map but keeps every point" do
    start = Time.zone.parse("2026-10-01 08:00")
    points = (0..20).map do |i|
      { latitude: 48.42 + i * 0.00005, longitude: 1.5 + (i.even? ? 0.0001 : -0.0001), recorded_at: start + (i * 5).seconds }
    end
    positions = GpsTrack.smoothed_positions(points)
    assert_equal 21, positions.size
    positions[2..-3].each { |position| assert_in_delta 1.5, position[:longitude], 0.00003 } # 2 m instead of 7 m
  end

  test "a track without points, or with a single one" do
    point = { latitude: 48.42, longitude: 1.5, recorded_at: "2026-10-01T08:00:00Z" }
    assert_equal [ 0, [], [], nil ], measures([])
    assert_equal [ 0, [ [ 1.5, 48.42 ] ], [ 48.42 ], nil ], measures([ point ])
  end

  test "points recorded at the same time count as one position" do
    points = [ 48.42, 48.43 ].map { |latitude| { latitude: latitude, longitude: 1.5, recorded_at: "2026-10-01T08:00:00Z" } }
    assert_equal 0, GpsTrack.distance_along(points)
    GpsTrack.smoothed_positions(points).each { |position| assert_in_delta 48.425, position[:latitude], 0.000001 }
  end

  private

  def measures(points)
    [ GpsTrack.distance_along(points), GpsTrack.simplified_track(points),
      GpsTrack.smoothed_positions(points).map { |position| position[:latitude] }, GpsTrack.arrival_zone(points) ]
  end
end
