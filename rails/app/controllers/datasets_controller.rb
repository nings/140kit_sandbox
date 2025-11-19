class DatasetsController < ApplicationController
  # SECURITY: Require login to access datasets
  before_filter :login_required

  def index
    # Only show datasets owned by the current user
    # For admins, show all datasets
    if current_user && Researcher.find(current_user.id).admin?
      @datasets = Dataset.all
    else
      @datasets = current_user ? Dataset.all(:researcher_id => current_user.id) : []
    end
  end

end
