# साफ run ke liye (optional)
Ticket.destroy_all
OrderItem.destroy_all
Order.destroy_all
Product.destroy_all
User.destroy_all
# 👤 USER
user = User.create!(
  name: "Divy Agarwal",
  email: "ujjvalgupta@startbitsolutions.com",
  password: "123456",
  phone: "9166060110",
)

# 🛍️ PRODUCTS
tshirt = Product.create!(name: "T-Shirt", price: 500, stock: 50)
shoes  = Product.create!(name: "Shoes", price: 1500, stock: 30)
watch  = Product.create!(name: "Watch", price: 2000, stock: 20)

# =========================================
# 🟢 1. PENDING ORDER (CANCEL TEST)
# =========================================
pending_order = Order.create!(
  user: user,
  status: "pending",
  total_amount: 500,
  refund: "refund_not_initiated",
  return_status: "return_not_initiated"
)

OrderItem.create!(order: pending_order, product: tshirt, quantity: 1)

# =========================================
# 🟡 2. SHIPPED ORDER (CANCEL BLOCK TEST)
# =========================================
shipped_order = Order.create!(
  user: user,
  status: "shipped",
  total_amount: 1500,
  refund: "refund_not_initiated",
  return_status: "return_not_initiated"
)

OrderItem.create!(order: shipped_order, product: shoes, quantity: 1)

# =========================================
# 🔵 3. DELIVERED ORDER (RETURN ELIGIBLE)
# =========================================
delivered_order = Order.create!(
  user: user,
  status: "delivered",
  total_amount: 2000,
  refund: "refund_not_initiated",
  return_status: "return_not_initiated",
  updated_at: 2.days.ago
)

OrderItem.create!(order: delivered_order, product: watch, quantity: 1)

# =========================================
# 🟣 4. RETURN INITIATED
# =========================================
return_initiated_order = Order.create!(
  user: user,
  status: "delivered",
  total_amount: 500,
  refund: "refund_not_initiated",
  return_status: "return_initiated",
  updated_at: 1.day.ago
)

OrderItem.create!(order: return_initiated_order, product: tshirt, quantity: 1)

# =========================================
# 🟤 5. RETURN COMPLETED → REFUND INITIATED
# =========================================
returned_order = Order.create!(
  user: user,
  status: "delivered",
  total_amount: 1500,
  refund: "refund_initiated",
  return_status: "returned",
  updated_at: 3.days.ago
)

OrderItem.create!(order: returned_order, product: shoes, quantity: 1)

# =========================================
# ⚫ 6. CANCELLED ORDER → REFUND INITIATED
# =========================================
cancelled_order = Order.create!(
  user: user,
  status: "cancelled",
  total_amount: 500,
  refund: "refund_initiated",
  return_status: "return_not_initiated"
)

OrderItem.create!(order: cancelled_order, product: tshirt, quantity: 1)

# =========================================
# ⚪ 7. REFUND COMPLETED
# =========================================
refunded_order = Order.create!(
  user: user,
  status: "cancelled",
  total_amount: 2000,
  refund: "refunded",
  return_status: "return_not_initiated"
)

OrderItem.create!(order: refunded_order, product: watch, quantity: 1)

puts "✅ Seed data created successfully!"
