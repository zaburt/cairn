class AvatarsController < ApplicationController
  PALETTE = %w[#ffc400 #f4a259 #8ab17d #7aa2c9 #c98bb9 #d9c27a].freeze

  def show
    user = User.find(params[:id])
    user.refresh_gravatar!
    expires_in 1.day, private: true

    if (image = user.avatar_image)
      send_data image.variant(:thumb).processed.download, type: image.blob.content_type, disposition: 'inline'
    else
      send_data initials_svg(user), type: 'image/svg+xml', disposition: 'inline'
    end
  end

  private
    def initials_svg(user)
      bg = PALETTE[user.id.to_i % PALETTE.size]
      text = ERB::Util.html_escape(user.initials)
      <<~SVG
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><circle cx="32" cy="32" r="32" fill="#{bg}"/><text x="32" y="32" dy=".35em" text-anchor="middle" font-family="sans-serif" font-size="26" font-weight="700" fill="#111">#{text}</text></svg>
      SVG
    end
end
