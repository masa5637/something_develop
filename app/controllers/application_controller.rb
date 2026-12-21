class ApplicationController < ActionController::Base
  before_action :configure_permitted_parameters, if: :devise_controller?

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [:username])
  end

  # No app iOS o login abre numa janela (modal). Depois de entrar ou se
  # cadastrar, o app fecha a janela e recarrega a tela que estava atrás.
  def after_sign_in_path_for(resource)
    hotwire_native_app? ? turbo_refresh_historical_location_path : super
  end

  # Mesma coisa ao sair: o app volta para a home e a recarrega deslogada.
  def after_sign_out_path_for(resource_or_scope)
    hotwire_native_app? ? turbo_refresh_historical_location_path : super
  end
end