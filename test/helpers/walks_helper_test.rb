require "test_helper"

class WalksHelperTest < ActionView::TestCase
  test "formats durations" do
    assert_equal "35 min", walk_duration(2100)
    assert_equal "1 h 05", walk_duration(3900)
    assert_equal "< 1 min", walk_duration(20)
    assert_equal "0 min", walk_duration(0)
  end

  test "formats distances in km with a comma" do
    assert_equal "2,3 km", walk_distance(2300)
  end

  test "names today and yesterday" do
    assert_equal "Aujourd'hui", walk_day(Time.current)
    assert_equal "Hier", walk_day(1.day.ago)
  end

  test "sums up play and swim phases" do
    assert_equal "🎾 12 min de jeu", walk_play_summary(walks(:evening))
    assert_equal "💦 1 baignade (8 min)", walk_swim_summary(walks(:evening))
    assert_nil walk_play_summary(walks(:morning))
  end

  test "builds a small map picture of the track, only when there is one" do
    url = walk_map_image_url(walks(:evening))
    assert_match %r{\Ahttps://api\.mapbox\.com/styles/v1/mapbox/outdoors-v12/static/path-4\+E08E45\(}, url
    assert_nil walk_map_image_url(walks(:morning))
  end

  test "shows the mood emojis of a walk" do
    assert_equal "⚡😴", walk_mood_emojis(Walk.new(moods: %w[energetic tired]))
  end

  test "describes the weather of a walk" do
    walk = Walk.new(weather_code: 61, temperature_celsius: 15.4, precipitation_mm: 0.4, wind_kmh: 12)
    assert_equal "🌧️ Pluie · 15 °C · vent 12 km/h · 0,4 mm de pluie", walk_weather(walk)
    assert_equal "🌧️ 15°", walk_weather_short(walk)
    assert_equal "☀️ Ensoleillé · 21 °C · vent 5 km/h",
                 walk_weather(Walk.new(weather_code: 0, temperature_celsius: 21, precipitation_mm: 0, wind_kmh: 5))
    assert_nil walk_weather(Walk.new)
  end
end
