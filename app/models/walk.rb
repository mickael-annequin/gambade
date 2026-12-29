class Walk < ApplicationRecord
  belongs_to :dog
  has_many :track_points, dependent: :delete_all
  has_many :encounters, dependent: :destroy
  has_many :activities, dependent: :delete_all
  # Walk photos are no longer shown, but the ones already saved stay. Needed to delete a walk that has some
  # (foreign key); destroy also deletes their images on Cloudinary.
  has_many :photos, class_name: "WalkPhoto", dependent: :destroy

  validates :started_at, presence: true
  validates :duration_seconds, presence: true, numericality: { only_integer: true, greater_than: 0, allow_nil: true }
  validates :distance_meters, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :dogs_met_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :distance_km_is_a_number
  validate :moods_are_known
  validates :comment, length: { maximum: 2000 }

  # How the dog was during the walk: several can be chosen.
  MOODS = {
    "energetic" => "⚡ Plein d'énergie",
    "happy" => "😊 Joyeux",
    "calm" => "😌 Calme",
    "tired" => "😴 Fatigué",
    "obedient" => "👍 Obéissant",
    "annoying" => "😤 Chiant"
  }.freeze

  # WMO weather codes (used by Open-Meteo) → what we show.
  WEATHERS = {
    [ 0 ] => "☀️ Ensoleillé",
    [ 1 ] => "🌤️ Plutôt ensoleillé",
    [ 2 ] => "⛅ Quelques nuages",
    [ 3 ] => "☁️ Couvert",
    [ 45, 48 ] => "🌫️ Brouillard",
    [ 51, 53, 55, 56, 57 ] => "🌦️ Bruine",
    [ 61, 63, 65, 66, 67 ] => "🌧️ Pluie",
    [ 80, 81, 82 ] => "🌧️ Averses",
    [ 71, 73, 75, 77, 85, 86 ] => "🌨️ Neige",
    [ 95, 96, 99 ] => "⛈️ Orage"
  }.freeze

  # Then by id: two walks starting at the same minute keep the same order from one page to the next.
  scope :most_recent_first, -> { order(started_at: :desc, id: :desc) }
  # The global map columns weigh a few KB per walk and only serve /walks/map. The stats load all the walks
  # of a period: they skip them (measured: 24 ms instead of 56 ms for 200 walks).
  scope :without_map_columns, -> { select(column_names - %w[map_track map_squares]) }

  # Saves a walk recorded live on the phone, with its GPS points, dogs met and play/swim phases, in one go.
  def self.create_from_track!(dog:, started_at:, ended_at:, points:, encounters: [], activities: [], client_id: nil)
    transaction do
      walk = dog.walks.create!(
        client_id: client_id,
        started_at: started_at,
        duration_seconds: [ (ended_at - started_at).round, 1 ].max,
        distance_meters: GpsTrack.distance_along(points).round,
        dogs_met_count: encounters.size,
        tracked: true,
        preview_track: GpsTrack.simplified_track(points)
      )
      if points.any?
        now = Time.current
        walk.track_points.insert_all!(points.map { |point| point.merge(created_at: now, updated_at: now) })
      end
      walk.refresh_map_columns! # from the saved points, exactly like for the older walks
      # A name typed during the walk that matches a friend ("Sid") links the encounter to that friend.
      encounters.each { |encounter| walk.encounters.create!(encounter.merge(friend: dog.friends.named(encounter[:dog_name]))) }
      activities.each { |activity| walk.activities.create!(activity) }
      walk
    end
  end

  # Walks saved before preview_track existed (until walks:fill_preview_tracks has run) need their
  # points to draw their small map: loads them in a single query, only for these walks.
  def self.preload_points_without_preview(walks)
    preload_points(walks.select { |walk| walk.tracked? && walk.preview_track.nil? })
    walks
  end

  # For the global map: the track drawn (at most 150 points) and the squares counted by PathFrequency.
  def self.map_columns(points)
    { map_track: GpsTrack.simplified_track(points, max_points: GpsTrack::MAP_MAX_POINTS), map_squares: PathFrequency.squares_of(points) }
  end

  # Same for the global map, for the walks saved before map_track existed (until walks:fill_map_tracks has run).
  def self.preload_points_without_map(walks)
    preload_points(walks.select { |walk| walk.map_track.nil? || walk.map_squares.nil? })
    walks
  end

  def self.preload_points(walks)
    ActiveRecord::Associations::Preloader.new(records: walks, associations: :track_points).call if walks.any?
  end
  private_class_method :preload_points

  # Uses the points already loaded by `includes`.
  def simplified_track(max_points: GpsTrack::PREVIEW_MAX_POINTS)
    GpsTrack.simplified_track(track_points, max_points: max_points)
  end

  # The small track of the walk cards: the saved one, or computed from the points for older walks.
  def card_track
    preview_track || (tracked? ? simplified_track : [])
  end

  # Saves the small track of the walk cards from the GPS points. Only this column changes
  # (not even updated_at), so it can be run again safely.
  def refresh_preview_track!
    update_column(:preview_track, GpsTrack.simplified_track(track_points.in_order.to_a))
  end

  # The track and the squares of the global map: the saved ones, or computed from the points for older walks.
  def global_map_track
    map_track || simplified_track(max_points: GpsTrack::MAP_MAX_POINTS)
  end

  def global_map_squares
    map_squares || PathFrequency.squares_of(track_points)
  end

  # Saves the track and the squares of the global map from the GPS points. Only these two columns change
  # (not even updated_at), so it can be run again safely.
  def refresh_map_columns!
    update_columns(self.class.map_columns(track_points.in_order.to_a))
  end

  # "☀️ Ensoleillé", or nil when the weather is not known.
  def weather_label
    WEATHERS.find { |codes, _label| codes.include?(weather_code) }&.last
  end

  # Needs a GPS track (to know where). In the middle of the walk.
  def fetch_weather!
    start = track_points.order(:recorded_at).first
    return if start.nil?

    report = WeatherReport.for(latitude: start.latitude, longitude: start.longitude,
                               time: started_at + (duration_seconds / 2).seconds)
    update!(report) if report
  end

  # [[longitude, latitude], ...] in time order, the format Mapbox expects.
  def track_coordinates
    GpsTrack.smoothed_positions(track_points.in_order.to_a).map { |position| [ position[:longitude], position[:latitude] ] }
  end

  # For the "cut the end" slider: see GpsTrack.
  def track_progress
    GpsTrack.track_progress(track_points.in_order.to_a)
  end

  def arrival_zone
    GpsTrack.arrival_zone(track_points.in_order.to_a)
  end

  # Length of the saved GPS track in meters, measured the current way.
  def track_distance
    points = track_points.in_order.map { |point| point.slice(:latitude, :longitude, :recorded_at).symbolize_keys }
    GpsTrack.distance_along(points).round
  end

  # Removes everything recorded after ended_at (e.g. the drive home when "Terminer" was forgotten),
  # then recomputes the duration, the distance and the number of dogs met.
  def trim_end!(ended_at)
    transaction do
      track_points.where("recorded_at > ?", ended_at).delete_all
      encounters.where("met_at > ?", ended_at).destroy_all
      activities.where("started_at > ?", ended_at).delete_all
      activities.where("ended_at > ?", ended_at).update_all(ended_at: ended_at)
      update!(
        duration_seconds: [ (ended_at - started_at).round, 1 ].max,
        distance_meters: track_distance,
        dogs_met_count: encounters.count
      )
      refresh_preview_track!
      refresh_map_columns!
    end
  end

  # Sorted in Ruby rather than with in_order, so activities and encounters preloaded by the
  # controller (includes) are not read again from the database.
  def activities_in_order
    activities.sort_by(&:started_at)
  end

  def encounters_in_order
    encounters.sort_by(&:met_at)
  end

  # Map markers for the play (🎾) and swim (💦) phases, at the place where they started.
  def activity_markers
    activities_in_order.filter_map do |activity|
      next if activity.latitude.nil?

      { icon: activity.play? ? "🎾" : "💦",
        times: "#{activity.started_at.strftime('%Hh%M')}–#{activity.ended_at.strftime('%Hh%M')}",
        coordinates: [ activity.longitude.to_f, activity.latitude.to_f ] }
    end
  end

  ENCOUNTER_GROUP_METERS = 15

  # Map markers for the dogs met, numbered in time order (1, 2, 3…). Encounters closer than
  # a few meters share one marker (e.g. "1–3"), otherwise they would hide each other.
  def encounter_markers
    groups = []
    encounters_in_order.each.with_index(1) do |encounter, number|
      next if encounter.latitude.nil?

      point = { latitude: encounter.latitude, longitude: encounter.longitude }
      group = groups.find { |g| GpsTrack.distance_between(g[:point], point) < ENCOUNTER_GROUP_METERS }
      group ||= (groups << { point: point, numbers: [], times: [] }).last
      group[:numbers] << number
      group[:times] << encounter.met_at.strftime("%Hh%M")
    end

    groups.map do |group|
      { label: numbers_label(group[:numbers]), times: group[:times],
        coordinates: [ group[:point][:longitude].to_f, group[:point][:latitude].to_f ] }
    end
  end

  # The form works in minutes and km; the database stores seconds and meters.
  def duration_minutes
    duration_seconds && duration_seconds / 60
  end

  def duration_minutes=(minutes)
    self.duration_seconds = minutes.present? ? (minutes.to_f * 60).round : nil
  end

  def distance_km
    distance_meters && distance_meters / 1000.0
  end

  # Accepts "2,3" (French keyboard) as well as "2.3". Anything else is kept to show an error.
  def distance_km=(km)
    @distance_km_input = km.to_s.strip.tr(",", ".")
    self.distance_meters = (@distance_km_input.to_f * 1000).round if distance_km_input_valid?
  end

  private

  # [1] -> "1", [1, 2, 3] -> "1–3", [2, 5] -> "2, 5"
  def numbers_label(numbers)
    return numbers.first.to_s if numbers.one?
    return "#{numbers.first}–#{numbers.last}" if numbers.each_cons(2).all? { |a, b| b == a + 1 }

    numbers.join(", ")
  end

  # Empty, "2" or "2.3" (the comma was already replaced by a dot).
  def distance_km_input_valid?
    @distance_km_input.nil? || @distance_km_input.match?(/\A(\d+(\.\d+)?)?\z/)
  end

  def moods_are_known
    errors.add(:moods, :inclusion) unless (moods - MOODS.keys).empty?
  end

  def distance_km_is_a_number
    errors.add(:distance_meters, :not_a_number) unless distance_km_input_valid?
  end
end
