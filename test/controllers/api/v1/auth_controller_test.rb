require "test_helper"

class Api::V1::AuthControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
  end

  test "login exitoso retorna token y datos del administrador" do
    post api_v1_auth_login_url, params: { email: @user.email, password: "password123" }, as: :json
    assert_response :success

    json = JSON.parse(response.body)
    assert_not_nil json["token"]
    assert_equal @user.email, json["user"]["email"]
    assert_equal @user.name, json["user"]["name"]
    assert_equal "admin", json["user"]["role"]
  end

  test "login con contraseña incorrecta retorna 401 unauthorized" do
    post api_v1_auth_login_url, params: { email: @user.email, password: "wrongpassword" }, as: :json
    assert_response :unauthorized

    json = JSON.parse(response.body)
    assert_includes json["error"], "inválidas"
  end

  test "me con token válido retorna datos del usuario administrador" do
    token = JsonWebToken.encode(user_id: @user.id)
    get api_v1_auth_me_url, headers: { "Authorization" => "Bearer #{token}" }, as: :json
    assert_response :success

    json = JSON.parse(response.body)
    assert_equal @user.id, json["user"]["id"]
    assert_equal @user.email, json["user"]["email"]
    assert_equal "admin", json["user"]["role"]
  end

  test "me sin token retorna 401 unauthorized" do
    get api_v1_auth_me_url, as: :json
    assert_response :unauthorized
  end

  test "logout retorna status 200 ok con token válido" do
    token = JsonWebToken.encode(user_id: @user.id)
    delete api_v1_auth_logout_url, headers: { "Authorization" => "Bearer #{token}" }, as: :json
    assert_response :success
  end
end