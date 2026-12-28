# A photo of a walk. Walk photos were removed from the app: none can be added or seen any more.
# The model and the table stay so that the photos already saved are kept (and deleted with their walk).
class WalkPhoto < ApplicationRecord
  belongs_to :walk
  has_one_attached :image

  validate :image_is_a_photo

  private

  def image_is_a_photo
    if !image.attached?
      errors.add(:image, :blank)
    elsif !image.content_type.start_with?("image/")
      errors.add(:image, :not_an_image)
    elsif image.byte_size > 20.megabytes
      errors.add(:image, :too_big)
    end
  end
end
