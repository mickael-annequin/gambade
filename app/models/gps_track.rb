# The calculations on a GPS track: distance, smoothing, simplified track, return to the start. Nothing is saved here.
# The points are in time order: TrackPoint records, or hashes with :latitude, :longitude and :recorded_at
# (track_progress only takes TrackPoint records).
class GpsTrack
  EARTH_RADIUS_METERS = 6_371_000

  SMOOTHING_SECONDS = 20

  # Total length of the path, in meters. Each GPS position is a few meters off, left or right:
  # going through every point zigzags and added ~15 % on a real walk. So the points are grouped
  # by slices of 20 seconds, and the path goes through the average position of each slice.
  def self.distance_along(points)
    time_slices(points).map { |slice| average_position(slice) }
                       .each_cons(2).sum { |from, to| distance_between(from, to) }
  end

  # Points (in time order, with recorded_at) → groups of the points recorded within 20 seconds.
  def self.time_slices(points)
    slices = []
    points.each do |point|
      new_slice = slices.empty? || point[:recorded_at].to_time - slices.last.first[:recorded_at].to_time >= SMOOTHING_SECONDS
      slices << [] if new_slice
      slices.last << point
    end
    slices
  end

  DISPLAY_SMOOTHING_SECONDS = 10

  # For the maps: each point replaced by the average of the points recorded 10 seconds before and after it.
  # The line follows the path instead of the GPS zigzag, and keeps its curves (all the points stay).
  def self.smoothed_positions(points)
    times = points.map { |point| point[:recorded_at].to_time }
    first = last = 0
    points.each_index.map do |index|
      first += 1 while times[index] - times[first] > DISPLAY_SMOOTHING_SECONDS
      last += 1 while last + 1 < points.size && times[last + 1] - times[index] <= DISPLAY_SMOOTHING_SECONDS
      average_position(points[first..last])
    end
  end

  def self.average_position(points)
    { latitude: points.sum { |point| point[:latitude].to_f } / points.size,
      longitude: points.sum { |point| point[:longitude].to_f } / points.size }
  end

  # Distance "as the crow flies" between two GPS points (haversine formula).
  def self.distance_between(from, to)
    lat1, lat2 = from[:latitude].to_f * Math::PI / 180, to[:latitude].to_f * Math::PI / 180
    delta_lat = lat2 - lat1
    delta_lng = (to[:longitude].to_f - from[:longitude].to_f) * Math::PI / 180
    a = Math.sin(delta_lat / 2)**2 + Math.cos(lat1) * Math.cos(lat2) * Math.sin(delta_lng / 2)**2
    2 * EARTH_RADIUS_METERS * Math.asin(Math.sqrt(a))
  end

  PREVIEW_MAX_POINTS = 80 # small map of the walk cards
  MAP_MAX_POINTS = 150 # global map

  # The track with at most max_points points (one in every n, plus the last one): same shape,
  # short enough to fit in the address of a map image. [[longitude, latitude], ...]
  def self.simplified_track(points, max_points: PREVIEW_MAX_POINTS)
    positions = smoothed_positions(points.sort_by { |point| point[:recorded_at].to_time })
    step = (positions.size / max_points.to_f).ceil.clamp(1..)
    kept = positions.each_slice(step).map(&:first)
    kept << positions.last if positions.any? && kept.last != positions.last
    kept.map { |position| [ position[:longitude], position[:latitude] ] }
  end

  # Each GPS point with its time and the distance walked so far, for the "cut the end" slider.
  # Measured like distance_along: what the walk will measure if it is cut at this point.
  def self.track_progress(points)
    meters_before = 0 # along the average positions of the previous slices
    previous_average = nil
    time_slices(points).flat_map do |slice|
      progress = slice.each_index.map do |index|
        meters = 0
        if previous_average
          meters = meters_before + distance_between(previous_average, average_position(slice.first(index + 1)))
        end
        point = slice[index]
        { at: point.recorded_at.iso8601, time: point.recorded_at.strftime("%Hh%M"),
          meters: meters.round, coordinates: [ point.longitude.to_f, point.latitude.to_f ] }
      end
      average = average_position(slice)
      meters_before += distance_between(previous_average, average) if previous_average
      previous_average = average
      progress
    end
  end

  # Walks are usually loops: the real end is probably where the track came back near the start.
  LEFT_START_METERS = 300 # farther than this, the walk had really left
  ARRIVAL_ZONE_METERS = 200
  BACK_TO_START_METERS = 50

  # For the "cut the end" slider: the indexes (in track_progress) of the last return near the start,
  # from the point entering the zone to the last one before leaving it again, and the probable end:
  # the first point really back at the start. nil when the walk never came back.
  def self.arrival_zone(points)
    from_start = points.map { |point| distance_between(points.first, point) }
    left_at = from_start.index { |meters| meters > LEFT_START_METERS }
    return if left_at.nil?

    entered_at = (left_at...points.size).select { |i| from_start[i] < ARRIVAL_ZONE_METERS }
                                       .select { |i| from_start[i - 1] >= ARRIVAL_ZONE_METERS }.last
    return if entered_at.nil?

    left_again_at = (entered_at...points.size).find { |i| from_start[i] >= ARRIVAL_ZONE_METERS }
    last = left_again_at ? left_again_at - 1 : points.size - 1
    suggested = (entered_at..last).find { |i| from_start[i] < BACK_TO_START_METERS } ||
                (entered_at..last).min_by { |i| from_start[i] }
    { from: entered_at, to: last, suggested: suggested }
  end
end
