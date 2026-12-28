require "test_helper"

class WalksControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in users(:mika)
  end

  test "lists my walks, with a map picture for tracked ones" do
    get walks_path
    assert_response :success
    assert_select "h2", "Octobre 2026"
    assert_select "img[src^='https://api.mapbox.com/'][loading='lazy']", 1
    assert_select "span[aria-label='Balade sans trajet GPS']", 1
    assert_select ".navbar-bottom a.active[aria-current='page']", /Balades/
    # Bootstrap's py-3 (!important) once hid the end of pages under the tab bar.
    assert_select "main.with-navbar-bottom:not(.py-3):not(.pb-3)"
  end

  test "the list doesn't load the GPS points of walks whose small track is saved" do
    walks(:evening).refresh_preview_track!
    assert_empty track_points_queries { get walks_path }
    assert_select "img[src^='https://api.mapbox.com/']", 1
  end

  test "the list loads in one query the points of GPS walks saved before the small track existed" do
    assert_nil walks(:evening).preview_track
    assert_equal 1, track_points_queries { get walks_path }.size
    assert_select "img[src^='https://api.mapbox.com/']", 1
  end

  test "shows 20 walks at a time, with a button for the next ones" do
    25.times { |i| add_walk(Time.zone.parse("2026-12-20 18:00") - i.days) } # + 2 walks in the fixtures
    get walks_path
    assert_select "a.walk-card", 20
    assert_select "turbo-frame#walks_page_1 turbo-frame#walks_page_2 a.small-action[href=?]", walks_path(page: 2), text: "Voir plus"
    assert_select "a.walk-card[data-turbo-frame='_top']", 20 # a walk opens as a whole page

    get walks_path(page: 2)
    assert_select "turbo-frame#walks_page_2 a.walk-card", 7
    assert_select "a", text: "Voir plus", count: 0
  end

  test "pages never skip nor repeat a walk, even walks starting at the same minute" do
    created = Array.new(25) { add_walk(Time.zone.parse("2026-12-01 18:00")).id }
    ids = [ 1, 2 ].flat_map do |page|
      get walks_path(page: page)
      css_select("a.walk-card").map { |link| link["href"][%r{/walks/(\d+)}, 1].to_i }
    end
    assert_equal created.reverse + [ walks(:evening).id, walks(:morning).id ], ids
  end

  test "an invalid page shows the first one" do
    [ "0", "-3", "abc", "" ].each do |page|
      get walks_path(page: page)
      assert_response :success
      assert_select "a.walk-card", 2
    end
    get walks_path(page: "99999999999999999999")
    assert_response :success
    assert_select "a.walk-card", 0
  end

  test "Voir plus doesn't repeat the title of the month continued from the previous page" do
    21.times { |i| add_walk(Time.zone.parse("2026-12-21 18:00") - i.days) } # page 2: Dec 1st, then October
    get walks_path(page: 2), headers: { "Turbo-Frame" => "walks_page_2" }
    assert_select "turbo-frame#walks_page_2 a.walk-card", 3
    assert_equal [ "Octobre 2026" ], css_select("h2.section-title").map { |title| title.text.strip }

    get walks_path(page: 2) # the same page opened on its own (without JavaScript): every title
    assert_equal [ "Décembre 2026", "Octobre 2026" ], css_select("h2.section-title").map { |title| title.text.strip }
  end

  test "shows a walk with its GPS track on the map" do
    get walk_path(walks(:evening))
    assert_response :success
    assert_select "[data-controller='map'][data-map-track-value='[[1.5012,48.4206],[1.502,48.4211]]']"
  end

  test "shows the dogs met on the map, numbered in time order" do
    get walk_path(walks(:evening))
    markers = JSON.parse(css_select("[data-controller='map']").first["data-map-encounters-value"])
    assert_equal [ { "label" => "1", "times" => [ "18h12" ], "coordinates" => [ 1.5015, 48.4208 ] } ], markers
  end

  test "shows the play and swim phases of a walk" do
    get walk_path(walks(:evening))
    assert_select "p", "🎾 12 min de jeu"
    assert_select "p", "💦 1 baignade (8 min)"
    markers = JSON.parse(css_select("[data-controller='map']").first["data-map-activities-value"])
    assert_equal [ { "icon" => "🎾", "times" => "18h10–18h22", "coordinates" => [ 1.5016, 48.4209 ] } ], markers
  end

  test "reads the friends of the dogs met in one query, not one per encounter" do
    walk = walks(:evening)
    3.times { |i| walk.encounters.create!(met_at: walk.started_at + (30 + i).minutes, friend: friends(:sid)) }
    friend_queries = 0
    count = ->(*, payload) { friend_queries += 1 if payload[:sql].include?('FROM "friends"') }
    ActiveSupport::Notifications.subscribed(count, "sql.active_record") { get walk_path(walk) }
    assert_response :success
    assert_equal 1, friend_queries
  end

  test "lists the dogs met, with a link to add details" do
    get walk_path(walks(:evening))
    first = css_select("a.encounter-card[href='#{edit_walk_encounter_path(walks(:evening), encounters(:first))}']").first
    assert_equal [ "1", "18h12", "Sid, Malinois" ],
                 [ ".encounter-number", "strong", ".encounter-details" ].map { |selector| first.at_css(selector).text.strip }
    assert_select ".encounter-list .encounter-card", 2
    assert_select ".encounter-card .encounter-no-position", "Position inconnue"
  end

  test "congratulates right after finishing a tracked walk" do
    get walk_path(walks(:evening), finished: true)
    assert_select "strong", "Bravo ! Balade terminée 🎉"
    assert_select "h2", "Rencontres (facultatif)"
  end

  test "lists the play and swim phases, each with a delete button" do
    get walk_path(walks(:evening))
    assert_select ".item-card", 2
    assert_select ".item-card", /Baignade\s+18h20 → 18h28\s+· 8 min/
    assert_select "form[action='#{walk_activity_path(walks(:evening), activities(:swim))}'] button.item-card-delete"
  end

  test "invites to add notes when there are none" do
    get walk_path(walks(:evening))
    assert_select "a[href='#{edit_walk_notes_path(walks(:evening))}']", /Ajouter des notes/
  end

  test "shows the moods and the comment of a walk" do
    walks(:evening).update!(moods: %w[happy annoying], comment: "Très joueur")
    get walk_path(walks(:evening))
    assert_equal [ "😊 Joyeux", "😤 Chiant" ], css_select(".walk-mood-tag").map { |tag| tag.text.strip }
    assert_select ".walk-comment", "Très joueur"
  end

  test "shows a walk entered by hand without a map nor cut link" do
    get walk_path(walks(:morning))
    assert_response :success
    assert_select "[data-controller='map']", count: 0
    assert_select ".walk-action", text: /Couper la fin/, count: 0
    assert_select ".walk-action", 2
  end

  test "offers to cut the end of a tracked walk" do
    get walk_path(walks(:evening))
    assert_select "a.walk-action[href='#{edit_walk_trim_path(walks(:evening))}']", /Couper la fin/
    assert_select ".walk-action", 3
    assert_select ".title-row a.back-button[href='#{walks_path}'][aria-label='Retour'] svg"
  end

  test "creates a walk entered by hand" do
    assert_difference "Walk.count", 1 do
      post walks_path, params: { walk: { started_at: "2026-10-02T18:05", duration_minutes: "35",
                                         distance_km: "2,3", dogs_met_count: "4" } }
    end
    walk = Walk.last
    assert_redirected_to walk_path(walk)
    assert_equal 2300, walk.distance_meters
    assert_not walk.tracked
  end

  test "does not create a walk without a duration" do
    assert_no_difference "Walk.count" do
      post walks_path, params: { walk: { started_at: "2026-10-02T18:05", duration_minutes: "" } }
    end
    assert_response :unprocessable_content
    assert_select "ul.alert-danger li", "Durée doit être rempli(e)"
  end

  test "updates a walk" do
    patch walk_path(walks(:evening)), params: { walk: { dogs_met_count: "5" } }
    assert_redirected_to walk_path(walks(:evening))
    assert_equal 5, walks(:evening).reload.dogs_met_count
  end

  test "deletes a walk" do
    assert_difference "Walk.count", -1 do
      delete walk_path(walks(:evening))
    end
    assert_redirected_to walks_path
  end

  test "a walk that still has a photo opens without it, and can be deleted" do
    walk = walks(:evening)
    walk.photos.create!(image: { io: file_fixture("dog.png").open, filename: "dog.png" })
    get walk_path(walk)
    assert_response :success
    assert_select "#photos", 0
    assert_select "dialog.photo-viewer", 0
    assert_select "#confirm-dialog", 1 # the confirmation of the delete button stays
    assert_no_match "res.cloudinary.com", response.body

    assert_difference -> { WalkPhoto.count } => -1, -> { Walk.count } => -1 do
      delete walk_path(walk)
    end
    assert_redirected_to walks_path
  end

  test "cannot open the walk of another account" do
    get walk_path(walks(:strangers_walk))
    assert_response :not_found
  end

  test "the global map shows all my GPS tracks, with a link to each walk" do
    get map_walks_path
    assert_response :success
    walks = JSON.parse(css_select(".walks-map").first["data-walks-map-walks-value"])
    assert_equal [ walk_path(walks(:evening)) ], walks.map { |walk| walk["url"] } # not the other account's walk
    assert_equal [ { "passes" => 1, "track" => [ [ 1.5012, 48.4206 ], [ 1.502, 48.4211 ] ] } ], walks.first["pieces"]
    assert_select ".walks-map-summary", /1 balade · 2,3 km au total/
  end

  test "the global map is the same whether the walks are filled or not yet, and then reads no GPS point" do
    # Fictional walks going back and forth on the same street, so that the colors change along the tracks.
    3.times do |n|
      points = (0...300).map do |i|
        { latitude: 48.43 + (i % 100) * 0.00004 + n * 0.00002, longitude: 1.50 + i * 0.00002 * (n + 1),
          recorded_at: Time.zone.parse("2026-10-0#{n + 2} 08:00") + (i * 3).seconds }
      end
      Walk.create_from_track!(dog: dogs(:rex), started_at: points.first[:recorded_at], ended_at: points.last[:recorded_at],
                              points: points)
    end
    Walk.update_all(map_track: nil, map_squares: nil) # like the walks saved before these columns
    get map_walks_path
    computed = css_select(".walks-map").first["data-walks-map-walks-value"]
    assert_operator JSON.parse(computed).flat_map { |walk| walk["pieces"].map { |piece| piece["passes"] } }.uniq.size, :>, 1

    Walk.where(tracked: true).find_each(&:refresh_map_columns!)
    point_queries = 0
    count = ->(*, payload) { point_queries += 1 if payload[:sql].include?("track_points") }
    ActiveSupport::Notifications.subscribed(count, "sql.active_record") { get map_walks_path }
    assert_equal computed, css_select(".walks-map").first["data-walks-map-walks-value"] # same tracks and colors
    assert_equal 0, point_queries
  end

  test "the global map shows a walk not filled yet next to filled ones" do
    walk = Walk.create_from_track!(dog: dogs(:rex), started_at: Time.zone.parse("2026-10-02 08:00"),
                                   ended_at: Time.zone.parse("2026-10-02 08:10"),
                                   points: [ { latitude: 48.4300, longitude: 1.5000, recorded_at: Time.zone.parse("2026-10-02 08:00") },
                                             { latitude: 48.4310, longitude: 1.5010, recorded_at: Time.zone.parse("2026-10-02 08:10") } ])
    assert_nil walks(:evening).map_track
    get map_walks_path
    urls = JSON.parse(css_select(".walks-map").first["data-walks-map-walks-value"]).map { |item| item["url"] }
    assert_equal [ walk_path(walk), walk_path(walks(:evening)) ], urls
  end

  test "the global map says when there is no GPS track yet" do
    TrackPoint.delete_all
    get map_walks_path
    assert_select ".walks-map", 0
    assert_select "p", /Aucun trajet GPS/
  end

  test "a GPS walk without weather fetches it in the background" do
    assert_enqueued_with(job: WalkWeatherJob, args: [ walks(:evening) ]) do
      get walk_path(walks(:evening))
    end
    walks(:evening).update!(weather_code: 0, temperature_celsius: 20, precipitation_mm: 0, wind_kmh: 5)
    assert_no_enqueued_jobs(only: WalkWeatherJob) { get walk_path(walks(:evening)) }
    assert_select ".activity-summary", /☀️ Ensoleillé · 20 °C/
  end

  private

  # A walk entered by hand for my dog.
  def add_walk(started_at)
    dogs(:rex).walks.create!(started_at: started_at, duration_seconds: 1800)
  end

  # The SQL queries reading the GPS points while the block runs.
  def track_points_queries(&block)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("track_points") }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &block)
    queries
  end
end
