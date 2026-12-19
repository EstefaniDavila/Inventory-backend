require "test_helper"

class Api::V1::ExpensesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @token = JsonWebToken.encode(user_id: @user.id)
    @headers = { "Authorization" => "Bearer #{@token}" }
  end

  test "POST /api/v1/expenses registra un gasto operativo válido" do
    assert_difference("Expense.count", 1) do
      post api_v1_expenses_url,
           params: {
             expense: {
               description: "Bolsas biodegradables",
               category: "Útiles / Bolsas / Empaques",
               amount: 25.50,
               expense_date: Date.current.to_s,
               payment_method: "cash",
               notes: "Paquete de 100"
             }
           },
           headers: @headers,
           as: :json
    end
    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "Bolsas biodegradables", json["expense"]["description"]
    assert_equal 25.5, json["expense"]["amount"]
  end

  test "POST /api/v1/expenses rechaza monto menor o igual a cero" do
    post api_v1_expenses_url,
         params: {
           expense: {
             description: "Pago de luz",
             category: "Servicios",
             amount: 0,
             expense_date: Date.current.to_s,
             payment_method: "cash"
           }
         },
         headers: @headers,
         as: :json
    assert_response :unprocessable_entity
  end

  test "GET /api/v1/expenses lista gastos operativos, compras confirmadas y resumen" do
    Expense.create!(
      description: "Delivery motorizado",
      category: "Transporte / Delivery",
      amount: 15.0,
      expense_date: Date.current,
      payment_method: "yape_plin",
      user: @user
    )

    get api_v1_expenses_url, headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal 1, json["expenses"].length
    assert json["purchases"].is_a?(Array)
    assert_equal 15.0, json["summary"]["today_operational"]
  end

  test "DELETE /api/v1/expenses/:id desactiva lógicamente el gasto" do
    exp = Expense.create!(
      description: "Error de tipeo",
      category: "Otros",
      amount: 10.0,
      expense_date: Date.current,
      payment_method: "cash",
      user: @user
    )

    delete api_v1_expense_url(exp), headers: @headers, as: :json
    assert_response :success
    assert_not exp.reload.active
  end

  test "GET /api/v1/expenses soporta paginación combinada 10 en 10 y búsqueda" do
    3.times do |i|
      Expense.create!(
        description: "Gasto paginado #{i}",
        category: "Servicios",
        amount: 10.0 + i,
        expense_date: Date.current,
        payment_method: "cash",
        user: @user
      )
    end

    get api_v1_expenses_url(page: 1, per_page: 2, search: "Gasto paginado"), headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal 2, json["items"].length
    assert_equal 3, json["pagination"]["total_count"]
    assert_equal 2, json["pagination"]["total_pages"]
    assert_equal 33.0, json["summary"]["filtered_operational"]
  end
end
