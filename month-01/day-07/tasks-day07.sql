-- Q1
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

top_countries AS (
	SELECT 
		country,
		COUNT(DISTINCT customer_id) AS customers_count,
		ROUND(AVG(line_revenue),2) AS avg_revenue
	FROM stg_sales
	GROUP BY country
	ORDER BY COUNT(DISTINCT customer_id) DESC, AVG(line_revenue) DESC
),

-- Q2
top_quantities AS (
	SELECT
		country,
		stock_code,
		SUM(quantity) AS total_quantity,
		RANK() OVER(PARTITION BY country ORDER BY SUM(quantity) DESC) AS rk
	FROM stg_sales
	GROUP BY country,stock_code
),

-- Q3
invoice_revenue AS (
    SELECT
        customer_id,
        invoice,
        MIN(invoice_date) AS invoice_date,
        SUM(line_revenue) AS invoice_revenue
    FROM stg_sales
    GROUP BY customer_id, invoice
)

SELECT
    customer_id,
    invoice,
    invoice_date,
    invoice_revenue,

    SUM(invoice_revenue) OVER (
        PARTITION BY customer_id
        ORDER BY invoice_date, invoice
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_spend

FROM invoice_revenue
ORDER BY customer_id, invoice_date, invoice;

-- Q4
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
,first_purchase_2011 AS (
    SELECT DISTINCT
        s.customer_id
    FROM stg_sales s
    WHERE s.invoice_date >= '2011-01-01'
      AND s.invoice_date < '2012-01-01'

      AND NOT EXISTS (
          SELECT 1
          FROM stg_sales o
          WHERE o.customer_id = s.customer_id
            AND o.invoice_date < '2011-01-01'
      )
)

SELECT
    EXTRACT(MONTH FROM s.invoice_date) AS purchase_month,
    COUNT(DISTINCT s.customer_id) AS new_customers
FROM stg_sales s
JOIN first_purchase_2011 fp
    ON s.customer_id = fp.customer_id
WHERE s.invoice_date >= '2011-01-01'
  AND s.invoice_date < '2012-01-01'
GROUP BY EXTRACT(MONTH FROM s.invoice_date)
ORDER BY purchase_month;


-- Q5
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

price_per_product AS (
	SELECT 
		stock_code,
		price,
		ROW_NUMBER() OVER(PARTITION BY stock_code ORDER BY invoice_date DESC) AS rw
	FROM stg_sales
)

SELECT 
	stock_code,
	price
FROM price_per_product
WHERE rw = 1;


-- Q6
WITH RECURSIVE december_dates AS (
    -- Anchor: first day
    SELECT DATE '2010-12-01' AS sales_date

    UNION ALL

    -- Recursive member: add one day
    SELECT sales_date + 1
    FROM december_dates
    WHERE sales_date < DATE '2010-12-31'
),
daily_invoices AS (
    SELECT
        invoice_date::date AS sales_date,
        COUNT(DISTINCT invoice) AS invoice_count
    FROM stg_sales
    WHERE invoice_date >= DATE '2010-12-01'
      AND invoice_date < DATE '2011-01-01'
    GROUP BY invoice_date::date
)
SELECT
    d.sales_date,
    COALESCE(di.invoice_count, 0) AS invoice_count
FROM december_dates d
LEFT JOIN daily_invoices di
    ON d.sales_date = di.sales_date
ORDER BY d.sales_date;
	