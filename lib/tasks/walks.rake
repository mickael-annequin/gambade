namespace :walks do
  # Only shows the changes. To save them: APPLY=1 bin/rails walks:recompute_distances
  desc "Recompute the distance of GPS walks with the current way of measuring"
  task recompute_distances: :environment do
    apply = ENV["APPLY"] == "1"
    km = ->(meters) { format("%.2f km", meters / 1000.0).tr(".", ",") }
    before_total = after_total = 0

    Walk.where(tracked: true).order(:started_at).each do |walk|
      next unless walk.track_points.exists?

      after = walk.track_distance
      puts "#{walk.started_at.strftime('%d/%m/%Y %Hh%M')}  #{km.call(walk.distance_meters)} → #{km.call(after)}"
      before_total += walk.distance_meters
      after_total += after
      walk.update!(distance_meters: after) if apply
    end

    puts "Total : #{km.call(before_total)} → #{km.call(after_total)}"
    puts apply ? "Distances enregistrées." : "Rien n'a été modifié (ajouter APPLY=1 pour enregistrer)."
  end

  # Only shows what it would do. To save: APPLY=1 bin/rails walks:fill_preview_tracks
  # Only fills the empty preview_track column of GPS walks (not the GPS points, the distance, nor updated_at):
  # running it again does nothing more.
  desc "Save the small track of the walk cards for the GPS walks that don't have it yet"
  task fill_preview_tracks: :environment do
    apply = ENV["APPLY"] == "1"
    walks = Walk.where(tracked: true, preview_track: nil).order(:started_at)

    walks.each do |walk|
      points = walk.track_points.count
      puts "#{walk.started_at.strftime('%d/%m/%Y %Hh%M')}  #{points} points GPS"
      walk.refresh_preview_track! if apply
    end

    puts "#{walks.size} balade(s) sans tracé de miniature."
    puts apply ? "Tracés enregistrés." : "Rien n'a été modifié (ajouter APPLY=1 pour enregistrer)."
  end

  # Only shows what it would do. To save: APPLY=1 bin/rails walks:fill_map_tracks
  # Only fills the empty map_track and map_squares columns of GPS walks (not the GPS points, the distance,
  # nor updated_at): running it again does nothing more. A walk that fails is skipped and the others are filled.
  desc "Save the track and the squares of the global map for the GPS walks that don't have them yet"
  task fill_map_tracks: :environment do
    apply = ENV["APPLY"] == "1"
    walks = Walk.where(tracked: true).where("map_track IS NULL OR map_squares IS NULL").order(:started_at).to_a
    failures = 0

    walks.each do |walk|
      puts "#{walk.started_at.strftime('%d/%m/%Y %Hh%M')}  #{walk.track_points.count} points GPS"
      walk.refresh_map_columns! if apply
    rescue StandardError => error
      failures += 1
      puts "  ÉCHEC : #{error.class}: #{error.message}"
    end

    puts "#{walks.size} balade(s) sans tracé de carte globale."
    puts apply ? "Tracés enregistrés." : "Rien n'a été modifié (ajouter APPLY=1 pour enregistrer)."
    abort "#{failures} balade(s) en échec : la carte les calcule à partir de leurs points." if failures.positive?
  end
end
