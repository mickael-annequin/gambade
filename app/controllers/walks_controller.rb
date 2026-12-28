class WalksController < ApplicationController
  before_action :require_dog
  before_action :set_walk, only: %i[edit update destroy]

  WALKS_PER_PAGE = 20
  MAX_PAGE = 10_000 # a huge ?page= would make the database offset overflow

  # 20 walks at a time; "Voir plus" loads the next 20 below them (Turbo Frame).
  # The GPS points are not loaded: the small maps use the saved preview_track.
  def index
    @page = params[:page].to_i.clamp(1, MAX_PAGE) # "abc" and "0" give the first page
    walks = current_dog.walks.most_recent_first.includes(:activities)
                       .offset((@page - 1) * WALKS_PER_PAGE).limit(WALKS_PER_PAGE + 1).to_a
    @more_walks = walks.size > WALKS_PER_PAGE
    @walks = Walk.preload_points_without_preview(walks.first(WALKS_PER_PAGE))
    # When "Voir plus" continues the month where the previous page ended, its title is not shown again.
    if @page > 1 && turbo_frame_request?
      previous_start = current_dog.walks.most_recent_first.offset((@page - 1) * WALKS_PER_PAGE - 1).pick(:started_at)
      @previous_month = previous_start&.to_date&.beginning_of_month
    end
  end

  def show
    # Activities and encounters (with their friend) are read once, for the lists and the map markers.
    @walk = current_dog.walks.includes(:activities, encounters: :friend).find(params[:id])
    @track = @walk.track_coordinates
    @activities = @walk.activities_in_order
    @encounters = @walk.encounters_in_order
    # Walks recorded before the weather feature (or when Open-Meteo didn't answer): try again.
    WalkWeatherJob.perform_later(@walk) if @walk.tracked? && @walk.weather_code.nil?
  end

  # All the tracks on one map.
  def map
    # The saved map_track and map_squares are enough: the GPS points are loaded only for older walks.
    @walks = Walk.preload_points_without_map(current_dog.walks.where(tracked: true).most_recent_first.to_a)
  end

  def new
    @walk = current_dog.walks.new(started_at: Time.current.change(sec: 0))
  end

  def create
    @walk = current_dog.walks.new(walk_params)
    if @walk.save
      redirect_to @walk, notice: "Balade enregistrée."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @walk.update(walk_params)
      redirect_to @walk, notice: "Balade mise à jour."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @walk.destroy
    redirect_to walks_path, notice: "Balade supprimée.", status: :see_other
  end

  private

  # Only look among my dog's walks, so nobody can open another account's walk by changing the id in the URL.
  def set_walk
    @walk = current_dog.walks.find(params[:id])
  end

  def walk_params
    params.require(:walk).permit(:started_at, :duration_minutes, :distance_km, :dogs_met_count)
  end
end
