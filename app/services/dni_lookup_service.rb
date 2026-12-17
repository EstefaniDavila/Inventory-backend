require "net/http"
require "json"
require "uri"

class DniLookupService
  APIS_NET_URL = "https://api.apis.net.pe/v2/reniec/dni".freeze
  TIMEOUT_SECONDS = 5

  def self.call(dni)
    new(dni).lookup
  end

  def initialize(dni)
    @dni = dni.to_s.strip
  end

  def lookup
    # 1. Validar que tenga exactamente 8 dígitos numéricos
    unless @dni.match?(/\A\d{8}\z/)
      return {
        success: false,
        message: "El DNI debe tener 8 dígitos.",
        status: :bad_request
      }
    end

    # 2. Validar presencia del token
    token = ENV["APIS_DNI_TOKEN"].to_s.strip
    if token.blank? && !Rails.env.test? && File.exist?(Rails.root.join(".env"))
      File.foreach(Rails.root.join(".env")) do |line|
        line = line.strip
        next if line.empty? || line.start_with?("#")
        if line.match(/\AAPIS_DNI_TOKEN=(.*)\z/)
          token = $1.strip.gsub(/\A["']|["']\z/, "")
          ENV["APIS_DNI_TOKEN"] = token
          break
        end
      end
    end

    if token.blank?
      return {
        success: false,
        message: "APIS_DNI_TOKEN no está configurado.",
        status: :service_unavailable
      }
    end

    # 3. Realizar consulta HTTP a APIS.net.pe
    uri = URI("#{APIS_NET_URL}?numero=#{@dni}")
    response = execute_http_request(uri, token)

    case response.code.to_i
    when 200
      data = JSON.parse(response.body) rescue {}
      nombres = data["nombres"].to_s.strip
      paterno = (data["apellidoPaterno"] || data["apellido_paterno"]).to_s.strip
      materno = (data["apellidoMaterno"] || data["apellido_materno"]).to_s.strip
      completo = data["nombre_completo"] || [nombres, paterno, materno].reject(&:blank?).join(" ").strip

      {
        success: true,
        data: {
          dni: (data["numeroDocumento"] || data["dni"] || @dni).to_s,
          nombres: nombres,
          apellido_paterno: paterno,
          apellido_materno: materno,
          nombre_completo: completo
        }
      }
    when 404, 422
      {
        success: false,
        message: "No se encontró información para el DNI ingresado.",
        status: :not_found
      }
    when 401, 403
      {
        success: false,
        message: "Token de APIS.net.pe inválido o no autorizado.",
        status: :unauthorized
      }
    else
      {
        success: false,
        message: "No se pudo consultar el DNI en este momento.",
        status: :bad_gateway
      }
    end
  rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED, SocketError => e
    Rails.logger.error("DNI lookup network error: #{e.class.name}")
    {
      success: false,
      message: "No se pudo consultar el DNI en este momento.",
      status: :gateway_timeout
    }
  rescue StandardError => e
    Rails.logger.error("DNI lookup unexpected error: #{e.class.name}")
    {
      success: false,
      message: "No se pudo consultar el DNI en este momento.",
      status: :internal_server_error
    }
  end

  def execute_http_request(uri, token)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = (uri.scheme == "https")
    http.open_timeout = TIMEOUT_SECONDS
    http.read_timeout = TIMEOUT_SECONDS

    request = Net::HTTP::Get.new(uri.request_uri)
    request["Authorization"] = "Bearer #{token}"
    request["Referer"] = "https://apis.net.pe/consulta-dni-api"
    request["Accept"] = "application/json"

    http.request(request)
  end
end
