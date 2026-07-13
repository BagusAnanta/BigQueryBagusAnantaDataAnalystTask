
SELECT status_clean, COUNT(*) AS total_order, SUM(shipping_fee) AS total_shipping_fee FROM `Toko_Peralatan_Dapur.orders` WHERE status_clean IS NOT null GROUP BY status_clean ORDER BY total_order DESC;


# Soal 1 : berapa total ongkos kirim yang dibayarkan ke pelanggan diseluruh pesanan
# sepanjang 2025, dan berapa rata rata ongkos kirim per pesanan

# with assumse we must get complete transaction

SELECT SUM(shipping_fee) AS total_shipping_fee, ROUND(AVG(shipping_fee), 2) AS average_shipping_fee FROM `Toko_Peralatan_Dapur.orders` WHERE order_id is not null and status_clean = 'complete' and EXTRACT(YEAR FROM sales_date) = 2025;

# Or get All shipping_fee without care status
SELECT SUM(shipping_fee) AS total_shipping_fee, ROUND(AVG(shipping_fee), 2) AS average_shipping_fee FROM `Toko_Peralatan_Dapur.orders` WHERE order_id is not null and EXTRACT(YEAR FROM sales_date) = 2025;

# Soal 2 : Sebutkan 5 Produk dengan Unit terjual paling banyak dari pesanan completed, apakah daftarnya berbeda dengan top 5 produk berdasarkan revenue ?

WITH product_qty AS (
  SELECT product_name,  SUM(quantity) AS total_qty
  FROM `Toko_Peralatan_Dapur.orders` 
  WHERE status_clean = 'complete' 
  GROUP BY product_name
  ORDER BY total_qty DESC
  LIMIT 5
) SELECT *, RANK() OVER(ORDER BY total_qty) AS qty_rank FROM product_qty;

WITH product_revenue AS (
  SELECT product_name,  SUM(total_sales) AS revenue
  FROM `Toko_Peralatan_Dapur.orders` 
  WHERE status_clean = 'complete' and product_name is not null 
  GROUP BY product_name
  LIMIT 5
) SELECT *, RANK() OVER(ORDER BY revenue) AS revenue_rank FROM product_revenue;

# diatas apakah daftarnya berbeda dengan top 5 produk berdasarkan revenue, iya benar berbeda

# Soal 3 Berapa jumlah pesanan dan total revenue completed selama Q4 (Oktober - Desember) 2025 ? 
SELECT COUNT(order_id) AS order_count, SUM(total_sales) AS total_revenue FROM `Toko_Peralatan_Dapur.orders` WHERE status_clean = 'complete' and EXTRACT(YEAR FROM sales_date) = 2025 and EXTRACT(QUARTER FROM sales_date) = 4;

# Soal 4 Kota mana yang memiliki rata rata ongkos kirim paling mahal, dan berapa selisihnya dengan kota yang paling murah
WITH city_shipping AS (
  SELECT
    city_clean,
    AVG(shipping_fee) AS average_shipping
  FROM `Toko_Peralatan_Dapur.orders`
  WHERE city_clean IS NOT NULL
  GROUP BY city_clean
),

highest_city AS (
  SELECT *
  FROM city_shipping
  ORDER BY average_shipping DESC
  LIMIT 1
),

lowest_city AS (
  SELECT *
  FROM city_shipping
  ORDER BY average_shipping ASC
  LIMIT 1
)

SELECT
  h.city_clean AS highest_city,
  ROUND(h.average_shipping, 2) AS highest_shipping,

  l.city_clean AS lowest_city,
  ROUND(l.average_shipping, 2) AS lowest_shipping,

  ROUND(
    h.average_shipping - l.average_shipping,
    2
  ) AS difference

FROM highest_city h
CROSS JOIN lowest_city l;

# Soal 5 Berapa total nilai rupiah dari pesanan yang berstatus refund, dan berapa persentasenya terhadapat gross sales setahun
WITH refund_sales AS (
  SELECT SUM(total_sales) AS refund_amount
  FROM `Toko_Peralatan_Dapur.orders` 
  WHERE status_clean = 'refund'
  AND EXTRACT(YEAR FROM sales_date) = 2025
),

gross_sales AS (
  SELECT SUM(quantity * price) AS gross_amount FROM `Toko_Peralatan_Dapur.orders`
  WHERE EXTRACT(YEAR FROM sales_date) = 2025
)

SELECT 
  refund_amount, 
  gross_amount, 
  ROUND(refund_amount / gross_amount * 100, 2) AS refund_percentage
  FROM refund_sales
CROSS JOIN gross_sales;

# Soal 6 Produk apa saja 5 teratas dengan rata - rata quantity per pesanan tertinggi, dengan syarat minimal 50 pesanan completed
  SELECT product_name, COUNT(order_id) AS order_count, AVG(quantity) AS average_quantity 
  FROM `Toko_Peralatan_Dapur.orders` 
  WHERE product_name is not null and status_clean = 'complete'
  GROUP BY product_name
  HAVING COUNT(order_id) >= 50
  ORDER BY average_quantity DESC
  LIMIT 5;

# Soal 7 Untuk masing - masing dari 3 kategori, bulan apa yang mencatat revenue completed tertinggi
WITH monthly_revenue AS (
   SELECT category_clean,EXTRACT(MONTH FROM sales_date) AS month, SUM(total_sales) AS revenue 
  FROM `Toko_Peralatan_Dapur.orders` 
  WHERE status_clean = 'complete' 
  GROUP BY category_clean,month
) 

SELECT * FROM (SELECT category_clean, month, revenue, RANK() OVER (PARTITION BY category_clean ORDER BY revenue DESC) AS revenue_rank FROM monthly_revenue) WHERE revenue_rank = 1;

# Soal 8 Dari 57 produk yang ada, berapa produk teratas yang menyumbang 80% dari total revenue completed

WITH product_revenue AS (
  SELECT
    product_name,
    SUM(total_sales) AS revenue
  FROM `Toko_Peralatan_Dapur.orders`
  WHERE status_clean = 'complete'
  GROUP BY product_name
),

pareto AS (
  SELECT
    product_name,
    revenue,

    SUM(revenue) OVER(
      ORDER BY revenue DESC
    ) AS cumulative_revenue,

    SUM(revenue) OVER() AS total_revenue

  FROM product_revenue
)

SELECT
  product_name,
  revenue,
  ROUND(
    cumulative_revenue / total_revenue * 100,
    2
  ) AS cumulative_percentage
FROM pareto
WHERE cumulative_revenue / total_revenue <= 0.8
ORDER BY revenue DESC;

# Soal 9 Untuk pelanggan dengan lebih dari 5 pesanan completed, berapa rata - rata jeda hari antara dua pesanan berturut - turut dan siapa pelanggan dengan jeda rata rata tersingkat
WITH customer_orders AS (
  SELECT
    customer_name,
    sales_date,

    LAG(sales_date) OVER(
      PARTITION BY customer_name
      ORDER BY sales_date
    ) AS previous_order_date

  FROM `Toko_Peralatan_Dapur.orders`
  WHERE status_clean = 'complete'
),

customer_gap AS (
  SELECT
    customer_name,
    DATE_DIFF(
      sales_date,
      previous_order_date,
      DAY
    ) AS gap_days
  FROM customer_orders
  WHERE previous_order_date IS NOT NULL
),

customer_avg_gap AS (
  SELECT
    customer_name,
    AVG(gap_days) AS avg_gap,
    COUNT(*) + 1 AS total_orders
  FROM customer_gap
  GROUP BY customer_name
  HAVING total_orders > 5
)

SELECT *
FROM customer_avg_gap
ORDER BY avg_gap ASC
LIMIT 1;

# Soal 10 Produk apa yang memiliki refund rate tertinggi,dan berapa potensi revenue yang bisa diselamatkan jika refund rate produk tersebut turun ke rata rata toko (~5%)
WITH product_stats AS (
  SELECT
    product_name,

    COUNT(*) AS total_orders,

    COUNTIF(status_clean = 'refund') AS refund_orders,

    SUM(total_sales) AS revenue

  FROM `Toko_Peralatan_Dapur.orders`
  GROUP BY product_name
),

refund_rate AS (
  SELECT
    *,
    refund_orders / total_orders AS refund_rate
  FROM product_stats
)

SELECT *
FROM refund_rate
ORDER BY refund_rate DESC
LIMIT 1;
