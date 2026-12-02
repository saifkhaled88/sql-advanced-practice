-- Task 1
WITH stg_sales AS (
    SELECT
        invoice,
        stockcode							  		  AS stock_code,	
        description,
        quantity::int                                 AS quantity,
        invoicedate::timestamp                       AS invoice_date,
        price::numeric(10,2)                          AS price,
        quantity::int * price::numeric(10,2)          AS line_revenue,
        NULLIF(TRIM(customer_id), '')::numeric::int   AS customer_id,
        country
    FROM bronze.online_retail_raw
    WHERE NULLIF(TRIM(customer_id), '') IS NOT NULL
      AND invoice NOT LIKE 'C%'
      AND quantity::int > 0
      AND price::numeric > 0
),

-- TASK 2
customer_per_month AS(
	SELECT
		customer_id,
		DATE_TRUNC('month', invoice_date) AS month,
		SUM(line_revenue) AS monthly_revenue
	FROM stg_sales
	GROUP BY customer_id , DATE_TRUNC('month', invoice_date)
),

customers_rank AS(
	SELECT
		customer_id,
		month,
		monthly_revenue,
		RANK() OVER(
		PARTITION BY month
		ORDER BY monthly_revenue DESC
		) AS rk,
		monthly_revenue * 100 / SUM(monthly_revenue) OVER(PARTITION BY month) AS percentage_revenue
	FROM customer_per_month
	
)

SELECT
    customer_id,
    month,
    monthly_revenue,
    ROUND(percentage_revenue, 2) AS percentage_revenue
FROM customers_rank
WHERE rk <= 5
ORDER BY month, rk;

-- TASK 3
WITH stg_sales AS (
    SELECT
        invoice,
        stockcode							  		  AS stock_code,	
        description,
        quantity::int                                 AS quantity,
        invoicedate::timestamp                       AS invoice_date,
        price::numeric(10,2)                          AS price,
        quantity::int * price::numeric(10,2)          AS line_revenue,
        NULLIF(TRIM(customer_id), '')::numeric::int   AS customer_id,
        country
    FROM bronze.online_retail_raw
    WHERE NULLIF(TRIM(customer_id), '') IS NOT NULL
      AND invoice NOT LIKE 'C%'
      AND quantity::int > 0
      AND price::numeric > 0
),

customer_revenue AS(
SELECT 
	customer_id,
	SUM(line_revenue) AS total_revenue
FROM stg_sales
GROUP BY customer_id
),

customer_position AS(
	SELECT
		customer_id,
		total_revenue,
		ROW_NUMBER() OVER (ORDER BY total_revenue DESC, customer_id) * 1.0
            / COUNT(*) OVER () AS position
	FROM customer_revenue
),

customer_segments AS (
    SELECT
        customer_id,
        total_revenue,
        CASE
            WHEN position <= 0.10 THEN 'High'
            WHEN position <= 0.50 THEN 'Medium'
            ELSE 'Low'
        END AS segment
    FROM customer_position
)

SELECT
    segment,
    COUNT(*)                                                         AS customers,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2)               AS pct_customers,
    ROUND(SUM(total_revenue), 2)                                     AS revenue,
    ROUND(SUM(total_revenue) * 100.0 / SUM(SUM(total_revenue)) OVER (), 2) AS pct_revenue
FROM customer_segments
GROUP BY segment
ORDER BY CASE segment WHEN 'High' THEN 1 WHEN 'Medium' THEN 2 ELSE 3 END;


-- TASK 4
WITH stg_sales AS (
    SELECT
        invoice,
        stockcode							  		  AS stock_code,	
        description,
        quantity::int                                 AS quantity,
        invoicedate::timestamp                       AS invoice_date,
        price::numeric(10,2)                          AS price,
        quantity::int * price::numeric(10,2)          AS line_revenue,
        NULLIF(TRIM(customer_id), '')::numeric::int   AS customer_id,
        country
    FROM bronze.online_retail_raw
    WHERE NULLIF(TRIM(customer_id), '') IS NOT NULL
      AND invoice NOT LIKE 'C%'
      AND quantity::int > 0
      AND price::numeric > 0
),

invoice_per_customer AS( 
SELECT
	customer_id,
	invoice,
	invoice_date
FROM stg_sales
GROUP BY customer_id, invoice, invoice_date
),

customer_invoice_count AS(
SELECT
	customer_id,
	invoice,
	invoice_date,
	ROW_NUMBER() OVER(PARTITION BY customer_id ORDER BY invoice_date ASC) AS rw,
	COUNT(*) OVER (PARTITION BY customer_id) AS total_invoices
FROM invoice_per_customer
),

customer_flags AS(
SELECT DISTINCT
	customer_id,
	CASE WHEN total_invoices >= 2 THEN 1 ELSE 0 END AS has_two_or_more
FROM customer_invoice_count
)

SELECT
    ROUND(
        SUM(has_two_or_more) * 100.0 / COUNT(*),
        2
    ) AS percentage_customers_two_or_more_invoices
FROM customer_flags;

	
-- TASK 4 PART 2
WITH stg_sales AS (
    SELECT
        invoice,
        quantity::INT AS quantity,
        invoicedate::TIMESTAMP AS invoice_date,
        price::NUMERIC(10,2) AS price,
        quantity::INT * price::NUMERIC(10,2) AS line_revenue,
        NULLIF(TRIM(customer_id), '')::NUMERIC::INT AS customer_id
    FROM bronze.online_retail_raw
    WHERE NULLIF(TRIM(customer_id), '') IS NOT NULL
      AND invoice NOT LIKE 'C%'
      AND quantity::INT > 0
      AND price::NUMERIC > 0
),

invoice_revenue AS (
    SELECT
        customer_id,
        invoice,
        invoice_date,
        SUM(line_revenue) AS invoice_revenue
    FROM stg_sales
    GROUP BY customer_id, invoice, invoice_date
),

ranked_invoices AS (
    SELECT
        customer_id,
        invoice,
        invoice_date,
        invoice_revenue,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY invoice_date, invoice
        ) AS invoice_sequence
    FROM invoice_revenue
),

classified_invoices AS (
    SELECT
        customer_id,
        invoice,
        invoice_revenue,
        CASE
            WHEN invoice_sequence = 1 THEN 'First Invoice'
            ELSE 'Repeat Invoice'
        END AS invoice_type
    FROM ranked_invoices
)

SELECT
    invoice_type,
    SUM(invoice_revenue) AS total_revenue,
    ROUND(
        SUM(invoice_revenue) * 100.0 /
        SUM(SUM(invoice_revenue)) OVER (),
        2
    ) AS revenue_percentage
FROM classified_invoices
GROUP BY invoice_type
ORDER BY total_revenue DESC;