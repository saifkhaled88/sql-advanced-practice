-- TASK 1
WITH RECURSIVE stg_sales AS (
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
daily_calendar AS(
	SELECT 
		   MIN(invoice_date)::DATE AS start_date,
		   MAX(invoice_date)::DATE AS end_date
	FROM stg_sales

	UNION ALL	

	SELECT 
		   start_date + 1,
		   end_date
	FROM daily_calendar
	WHERE start_date < end_date
),

daily_revenue AS(
	SELECT 
		   s.line_revenue,
		   d.start_date AS start_date
	FROM stg_sales s
	LEFT JOIN daily_calendar d
	ON s.invoice_date::DATE = d.start_date
	WHERE s.line_revenue = 0
)

SELECT *
FROM daily_revenue
ORDER BY start_date;



-- TASK 2
WITH RECURSIVE stg_sales AS (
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
monthly_calendar AS (
    SELECT
        DATE_TRUNC('month', MIN(invoice_date))::DATE AS start_month,
        DATE_TRUNC('month', MAX(invoice_date))::DATE AS end_month
    FROM stg_sales

    UNION ALL

    SELECT
        (start_month + INTERVAL '1 month')::DATE,
        end_month
    FROM monthly_calendar
    WHERE start_month < end_month
),

monthly_revenue AS (
    SELECT
        DATE_TRUNC('month', invoice_date)::DATE AS invoice_month,
        SUM(line_revenue)                       AS total_revenue
    FROM stg_sales
    GROUP BY DATE_TRUNC('month', invoice_date)
)

SELECT
    c.start_month                                              AS revenue_month,
    COALESCE(r.total_revenue, 0)                               AS total_revenue,
    SUM(COALESCE(r.total_revenue, 0)) OVER (ORDER BY c.start_month) AS running_total,
    r.total_revenue IS NULL                                    AS was_missing
FROM monthly_calendar c
LEFT JOIN monthly_revenue r
    ON c.start_month = r.invoice_month
ORDER BY c.start_month;



-- TASK 3
CREATE TEMP TABLE employees (
    id INT PRIMARY KEY,
    name VARCHAR(50),
    manager_id INT
);

INSERT INTO employees (id, name, manager_id)
VALUES
    (1, 'John', NULL),
    (2, 'Sarah', 1),
    (3, 'Michael', 1),
    (4, 'David', 2),
    (5, 'Emma', 2),
    (6, 'James', 3),
    (7, 'Robert', 3);

WITH RECURSIVE employee_hierarchy AS (

    -- Anchor Member
    SELECT
        id,
        name,
        manager_id,
        1 AS depth,
        name::TEXT AS path
    FROM employees
    WHERE manager_id IS NULL

    UNION ALL

    -- Recursive Member
    SELECT
        e.id,
        e.name,
        e.manager_id,
        eh.depth + 1,
        eh.path || ' > ' || e.name
    FROM employees e
    JOIN employee_hierarchy eh
        ON e.manager_id = eh.id

)

SELECT *
FROM employee_hierarchy
ORDER BY path;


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

date_reference AS (
    -- Layer 2: Find the latest date in the dataset
    SELECT
        MAX(invoice_date)::date AS latest_date
    FROM stg_sales
),

customer_facts AS (
	SELECT
		customer_id,
		MIN(invoice_date)::DATE AS first_purchase_date,
		MAX(invoice_date)::DATE AS last_purchase_date,
		COUNT(DISTINCT invoice) AS number_of_invoices,
		SUM(line_revenue) AS total_revenue
	FROM stg_sales
	GROUP BY customer_id
),

customer_segments AS (
    -- Layer 4: Calculate recency and assign labels
    SELECT
        cf.*,
        dr.latest_date,
        dr.latest_date - cf.last_purchase_date AS recency_days,
        CASE
            WHEN dr.latest_date - cf.last_purchase_date <= 90
                THEN 'Active'
            WHEN dr.latest_date - cf.last_purchase_date <= 180
                THEN 'At risk'
            ELSE 'Lost'
        END AS customer_label
    FROM customer_facts cf
    CROSS JOIN date_reference dr
),

segment_summary AS (
    -- Layer 5: Aggregate customer metrics by segment
    SELECT
        customer_label,
        COUNT(*) AS customers,
        ROUND(
            COUNT(*)::numeric
            / NULLIF(SUM(COUNT(*)) OVER (), 0) * 100,
            2
        ) AS customer_share_pct,

        ROUND(SUM(total_revenue), 2) AS revenue,

        ROUND(
            SUM(total_revenue)
            / NULLIF(SUM(SUM(total_revenue)) OVER (), 0) * 100,
            2
        ) AS revenue_share_pct,

        ROUND(AVG(total_revenue), 2) AS avg_revenue_per_customer

    FROM customer_segments
    GROUP BY customer_label
)

SELECT *
FROM segment_summary
ORDER BY
    CASE customer_label
        WHEN 'Active' THEN 1
        WHEN 'At risk' THEN 2
        WHEN 'Lost' THEN 3
    END;