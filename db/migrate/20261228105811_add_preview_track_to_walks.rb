# The small track drawn on the walk cards ([[lng, lat], ...], at most 80 points), saved once
# instead of recomputed from all the GPS points at each display. Empty (nil) for the walks saved
# before: see the task walks:fill_preview_tracks. Only adds an empty column: no existing data changes.
class AddPreviewTrackToWalks < ActiveRecord::Migration[8.1]
  def change
    add_column :walks, :preview_track, :jsonb
  end
end
