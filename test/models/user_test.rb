require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "debe ser válido con atributos correctos y rol admin" do
    user = User.new(
      name: "Administrador Test",
      email: "nuevo.admin@casadeproductosnaturalesdayan.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin"
    )
    assert user.valid?
    assert_equal "admin", user.role
  end

  test "asigna automáticamente rol admin por defecto" do
    user = User.new(
      name: "Admin Auto",
      email: "auto@casadeproductosnaturalesdayan.com",
      password: "password123"
    )
    user.valid?
    assert_equal "admin", user.role
  end

  test "requiere nombre" do
    user = User.new(email: "sin_nombre@casadeproductosnaturalesdayan.com", password: "password123")
    assert_not user.valid?
    assert_includes user.errors[:name], "can't be blank"
  end

  test "requiere email único" do
    existente = users(:one)
    duplicado = User.new(
      name: "Otro",
      email: existente.email.upcase,
      password: "password123"
    )
    assert_not duplicado.valid?
    assert_includes duplicado.errors[:email], "has already been taken"
  end

  test "requiere contraseña de mínimo 6 caracteres al crear" do
    user = User.new(name: "Test", email: "pass_corto@casadeproductosnaturalesdayan.com", password: "123")
    assert_not user.valid?
    assert_includes user.errors[:password], "is too short (minimum is 6 characters)"
  end

  test "autenticación con contraseña correcta y errónea" do
    user = users(:one)
    assert user.authenticate("password123")
    assert_not user.authenticate("wrongpassword")
  end
end