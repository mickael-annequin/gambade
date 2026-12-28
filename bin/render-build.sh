#!/usr/bin/env bash
# Build steps run by Render at each deploy.
set -o errexit

bundle install
# Start from scratch: Render's build cache once served an old compiled CSS.
bin/rails assets:clobber
bin/rails assets:precompile
bin/rails assets:clean
bin/rails db:migrate
bin/rails db:seed

# Give their small track to the older walks (only fills empty preview_track columns: nothing left to do
# the next times). A failure shows in the logs but must not block the deploy: the list works without it.
APPLY=1 bin/rails walks:fill_preview_tracks || echo "WARNING: walks:fill_preview_tracks failed, see the error above."
# Same for the track and the squares of the global map (only fills empty map_track / map_squares columns).
# A failure must not block the deploy either: the map computes these walks from their points.
APPLY=1 bin/rails walks:fill_map_tracks || echo "WARNING: walks:fill_map_tracks failed, see the error above."
