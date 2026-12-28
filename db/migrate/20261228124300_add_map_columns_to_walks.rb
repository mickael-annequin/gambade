# For the global map (/walks/map), saved once instead of recomputed from all the GPS points at each display:
# - map_track: the track drawn on the map ([[lng, lat], ...], at most 150 points);
# - map_squares: the squares of PathFrequency the walk counts in ([[row, column], ...]).
# Empty (nil) for the walks saved before: see the task walks:fill_map_tracks.
# Only adds empty columns: no existing data changes.
class AddMapColumnsToWalks < ActiveRecord::Migration[8.1]
  def change
    add_column :walks, :map_track, :jsonb
    add_column :walks, :map_squares, :jsonb
  end
end
