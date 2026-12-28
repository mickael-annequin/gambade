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
end
