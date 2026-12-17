puts "=== USERS ==="
User.all.each do |u|
  puts "ID: #{u.id}, Email: #{u.email}, Name: #{u.name}, Role: #{u.role}"
end

puts "\n=== BUSINESS SETTINGS ==="
BusinessSetting.all.each do |bs|
  puts bs.attributes.inspect
end

puts "\n=== CASH SHIFTS ==="
CashShift.all.each do |cs|
  puts "ID: #{cs.id}, Status: #{cs.status}, Initial: #{cs.initial_amount}, Cash: #{cs.counted_cash_amount}, Sales: #{cs.total_sales}"
end

puts "\n=== PRODUCTS ==="
Product.all.each do |p|
  puts "ID: #{p.id}, Code: #{p.internal_code}, Name: #{p.name}"
end

puts "\n=== COMPANIES ==="
Company.all.each do |c|
  puts "ID: #{c.id}, RUC: #{c.ruc}, Name: #{c.business_name}"
end

puts "\n=== CATEGORIES ==="
Category.all.each do |c|
  puts "ID: #{c.id}, Name: #{c.name}"
end

puts "\n=== BRANDS ==="
Brand.all.each do |b|
  puts "ID: #{b.id}, Name: #{b.name}"
end
