-- TASK 1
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
revenue_per_invoice AS (
    SELECT
        customer_id,
        invoice,
        line_revenue
    FROM stg_sales
    GROUP BY customer_id, invoice,line_revenue
)

SELECT
	customer_id,
        invoice,
		line_revenue
FROM revenue_per_invoice
WHERE line_revenue > (
	SELECT AVG(line_revenue) AS avg_revenue
	FROM revenue_per_invoice
)
ORDER BY line_revenue DESC;

-- TASK 2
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
)

SELECT DISTINCT
    customer_id,
    invoice,
    invoice_date
FROM stg_sales
WHERE invoice IS NOT NULL
  AND customer_id IS NOT NULL
  AND invoice_date IN (
      SELECT invoice_date
      FROM stg_sales
      WHERE invoice_date >= '2010-12-01'
        AND invoice_date < '2011-01-01'
  );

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
)
SELECT DISTINCT customer_id
FROM stg_sales
WHERE invoice_date >= '2010-01-01'
  AND invoice_date < '2011-01-01'
  AND customer_id IS NOT NULL

  AND customer_id NOT IN (
      SELECT customer_id
      FROM stg_sales
      WHERE invoice_date >= '2011-01-01'
        AND invoice_date < '2012-01-01'
        AND customer_id IS NOT NULL
  );

 -------------------------------------------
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
)
 SELECT DISTINCT customer_id
FROM stg_sales s
WHERE s.invoice_date >= '2010-01-01'
  AND s.invoice_date < '2011-01-01'
  AND s.customer_id IS NOT NULL

  AND NOT EXISTS (
	SELECT 1
	FROM stg_sales s2
	WHERE s2.customer_id = s.customer_id
	  AND  s2.invoice_date >= '2011-01-01'
	  AND s2.invoice_date < '2012-01-01'
  );
------------------------------------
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
)
SELECT DISTINCT s.customer_id
FROM stg_sales s
LEFT JOIN stg_sales s2
    ON s.customer_id = s2.customer_id
    AND s2.invoice_date >= '2011-01-01'
    AND s2.invoice_date < '2012-01-01'

WHERE s.invoice_date >= '2010-01-01'
  AND s.invoice_date < '2011-01-01'
  AND s.customer_id IS NOT NULL
  AND s2.customer_id IS NULL;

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
ranked_invoices AS (
    SELECT
        customer_id,
        invoice,
        invoice_date,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY invoice_date DESC, invoice DESC
        ) AS rn
    FROM stg_sales
)
SELECT
    customer_id,
    invoice,
    invoice_date
FROM ranked_invoices
WHERE rn = 1
ORDER BY customer_id;