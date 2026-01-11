Select *
From Portfolio_Project..['Year 2009-2010$']
Order by 5,8


--Select *
--From Portfolio_Project..['Year 2010-2011$']
--Order by 7,8

--Determining Data Range for this dataset (2009-2010)

SELECT 
    MIN(InvoiceDate) AS oldest_date,
    MAX(InvoiceDate) AS newest_date,
    -- Calculate the total days
    DATEDIFF(DAY, MIN(InvoiceDate), MAX(InvoiceDate)) AS total_days_in_data
FROM Portfolio_Project..['Year 2009-2010$'];

--Determining the number of unique customers, products & invoices

SELECT 
    COUNT(DISTINCT [Customer ID]) AS Unique_Customers,
    COUNT(DISTINCT [StockCode]) AS Unique_Products,
    COUNT(DISTINCT [Invoice]) AS Unique_Invoices,
    COUNT(*) AS total_transactions
FROM Portfolio_Project..['Year 2009-2010$'];
   
   --Determine if there are negative quantities(Returned products)
SELECT 
    SUM(CASE WHEN quantity < 0 THEN 1 ELSE 0 END) AS negative_qty_count,
    COUNT(*) AS total_transactions,
    -- Calculate the percentage of returns
    100.0 * SUM(CASE WHEN quantity < 0 THEN 1 ELSE 0 END) / COUNT(*) AS return_percentage
FROM Portfolio_Project..['Year 2009-2010$'];

--SELECT 
--    Invoice,
--    StockCode,
--    Description,
--    Quantity,
--    Price,
--    InvoiceDate,
--    [Customer ID],
--FROM Portfolio_Project..['Year 2009-2010$']
--WHERE quantity < 0
--LIMIT 10;

-- Determining Records with NULL Customer ID
SELECT 
    COUNT(*) AS null_customer_count,
    100.0 * COUNT(*) / (SELECT COUNT(*) FROM Portfolio_Project..['Year 2009-2010$']) AS null_percentage
FROM Portfolio_Project..['Year 2009-2010$']
WHERE [Customer ID] IS NULL;

SELECT 
    COUNT(*) AS country_count
FROM Portfolio_Project..['Year 2009-2010$']
WHERE [Customer ID] IS NULL
GROUP BY Country
ORDER BY country_count DESC;


-- Creating a MasterQuery with CTEs
-- Purpose for this is to Create clean, analysis-ready dataset with cohort assignments
-- Steps: 1. Clean data, 2. Flag returns, 3. Calculate metrics, 4. Assign cohorts


WITH 
-- Step 1: Initial cleaning and filtering
cleaned_data AS (
    SELECT 
        Invoice,
        Stockcode,
        Description,
        Quantity,

        -- Ensure positive quantity for calculations (absolute value)
        ABS(Quantity) AS abs_quantity,
        InvoiceDate,
        Price,
        [Customer ID],
        Country,
        -- Flag returns (negative quantities)
        CASE 
            WHEN Quantity < 0 THEN 1 
            ELSE 0 
        END AS is_return,
        -- Calculate extended amount (before handling returns)
        Quantity * Price AS extended_amount
    FROM Portfolio_Project..['Year 2009-2010$']
    WHERE 1=1
        -- Remove invalid data
        AND [Customer ID] IS NOT NULL  -- Exclude NULL customers for cohort analysis
        AND Quantity != 0  -- Remove zero quantities (meaningless transactions)
        AND Price > 0  -- Remove free or negative priced items

        -- Remove test/administrative invoices (common pattern: starting with letters)
        AND Invoice NOT LIKE 'C%'  -- Credit notes already handled by is_return flag
        AND Invoice NOT LIKE 'TEST%'
        AND Invoice NOT LIKE 'A%'  -- Adjust as needed based on your data
        -- Optional: Filter by date range if needed
        -- AND invoice_date BETWEEN '01-12-2009' AND '31-12-2010'
),

-- Step 2: Calculate customer's first purchase (cohort anchor)

customer_first_purchase AS (
    SELECT 
        [Customer ID],
        -- Get the FIRST invoice date for each customer (cohort anchor)
        MIN(InvoiceDate) AS first_purchase_date,
        -- Extract year-month for cohort grouping
        DATEFROMPARTS(
            YEAR(MIN(InvoiceDate)), 
            MONTH(MIN(InvoiceDate)), 
            1
        ) AS cohort_month
    FROM cleaned_data
    WHERE is_return = 0  -- Only consider purchases (not returns) for cohort assignment
    GROUP BY [Customer ID]
),

-- Step 3: Join cohort info and calculate metrics
enriched_data AS (
    SELECT 
        cd.*,
        cfp.first_purchase_date,
        cfp.cohort_month,
        -- Calculate cohort index: months between purchase and first purchase
        DATEDIFF(MONTH, cfp.first_purchase_date, cd.InvoiceDate) AS cohort_index,
        -- Calculate sale amount (positive for purchases, negative for returns)
        CASE 
            WHEN cd.is_return = 1 THEN -1 * (cd.abs_quantity * cd.Price)
            ELSE cd.abs_quantity * cd.Price
        END AS total_sale_amount,
        -- Calculate gross amount (always positive for reporting)
        cd.abs_quantity * cd.Price AS gross_sale_amount
    FROM cleaned_data cd
    LEFT JOIN customer_first_purchase cfp
        ON cd.[Customer ID] = cfp.[Customer ID]
)

-- Step 4: Final output (you can SELECT INTO a new table or just view results)
SELECT 
    Invoice,
    StockCode,
    Description,
    -- Original quantity (negative for returns)
    Quantity,
    abs_quantity,
    InvoiceDate,
    Price,
    [Customer ID],
    Country,
    is_return,
    total_sale_amount,
    gross_sale_amount,
    first_purchase_date,
    cohort_month,
    cohort_index,

    -- Additional useful calculations
    CASE 
        WHEN cohort_index = 0 THEN 'New Customer'
        WHEN cohort_index > 0 THEN 'Returning Customer'
        ELSE 'Error' 
    END AS customer_type,
    -- Year-month of purchase for time series
    DATEFROMPARTS(YEAR(InvoiceDate), MONTH(InvoiceDate), 1) AS purchase_month
FROM enriched_data
-- Filter out returns from first purchase calculation edge cases
WHERE cohort_index IS NOT NULL
-- Optional: Order for review
ORDER BY [Customer ID], InvoiceDate;

 


-- Summary Statistics
/*SELECT 
    cohort_month,
    COUNT(DISTINCT [Customer ID]) AS cohort_size,
    AVG(total_sale_amount) AS avg_spend
FROM cohort_analysis_master
WHERE is_return = 0
GROUP BY cohort_month
ORDER BY cohort_month;*/

---To determine values for Top 10 Customers

SELECT TOP 10 *
FROM Portfolio_Project..['Year 2009-2010$'];

--To get clean data for Top 10
WITH cleaned_data AS (
    SELECT 
        Invoice,
        Stockcode,
        Description,
        Quantity,

        -- Ensure positive quantity for calculations (absolute value)
        ABS(Quantity) AS abs_quantity,
        InvoiceDate,
        Price,
        [Customer ID],
        Country,
        -- Flag returns (negative quantities)
        CASE 
            WHEN Quantity < 0 THEN 1 
            ELSE 0 
        END AS is_return,
        -- Calculate extended amount (before handling returns)
        Quantity * Price AS extended_amount
    FROM Portfolio_Project..['Year 2009-2010$']
    WHERE 1=1
        -- Remove invalid data
        AND [Customer ID] IS NOT NULL  -- Exclude NULL customers for cohort analysis
        AND Quantity != 0  -- Remove zero quantities (meaningless transactions)
        AND Price > 0  -- Remove free or negative priced items

        -- Remove test/administrative invoices (common pattern: starting with letters)
        AND Invoice NOT LIKE 'C%'  -- Credit notes already handled by is_return flag
        AND Invoice NOT LIKE 'TEST%'
        AND Invoice NOT LIKE 'A%'  -- Adjust as needed based on your data
        -- Optional: Filter by date range if needed
        -- AND invoice_date BETWEEN '01-12-2009' AND '31-12-2010'
)
SELECT TOP 10 *
FROM cleaned_data;

--To get Customer's cohorts for Top 10
WITH cleaned_data AS (SELECT 
        Invoice,
        Stockcode,
        Description,
        Quantity,

        -- Ensure positive quantity for calculations (absolute value)
        ABS(Quantity) AS abs_quantity,
        InvoiceDate,
        Price,
        [Customer ID],
        Country,
        -- Flag returns (negative quantities)
        CASE 
            WHEN Quantity < 0 THEN 1 
            ELSE 0 
        END AS is_return,
        -- Calculate extended amount (before handling returns)
        Quantity * Price AS extended_amount
    FROM Portfolio_Project..['Year 2009-2010$']
    WHERE 1=1
        -- Remove invalid data
        AND [Customer ID] IS NOT NULL  -- Exclude NULL customers for cohort analysis
        AND Quantity != 0  -- Remove zero quantities (meaningless transactions)
        AND Price > 0  -- Remove free or negative priced items

        -- Remove test/administrative invoices (common pattern: starting with letters)
        AND Invoice NOT LIKE 'C%'  -- Credit notes already handled by is_return flag
        AND Invoice NOT LIKE 'TEST%'
        AND Invoice NOT LIKE 'A%'  -- Adjust as needed based on your data
        -- Optional: Filter by date range if needed
        -- AND invoice_date BETWEEN '01-12-2009' AND '31-12-2010'
),
customer_first_purchase AS 
(SELECT  [Customer ID],
  -- Get the FIRST invoice date for each customer (cohort anchor)
  MIN(InvoiceDate) AS first_purchase_date,
  -- Extract year-month for cohort grouping
  DATEFROMPARTS(YEAR(MIN(InvoiceDate)), MONTH(MIN(InvoiceDate)), 1) AS cohort_month
    FROM cleaned_data
    WHERE is_return = 0  -- Only consider purchases (not returns) for cohort assignment
    GROUP BY [Customer ID]
    )
SELECT TOP 10 * FROM customer_first_purchase
ORDER BY first_purchase_date;


-- Create View For Visualization

-- First, drop the view if it exists
IF OBJECT_ID('vw_ecommerce_visualization', 'V') IS NOT NULL
    DROP VIEW vw_ecommerce_visualization;
GO

-- Now create the view
CREATE VIEW vw_ecommerce_visualization AS
WITH cleaned_data AS (
    SELECT 
        Invoice,
        StockCode,  -- Fixed: Was 'Stockcode' (case sensitive)
        Description,
        Quantity,
        ABS(Quantity) AS abs_quantity,
        InvoiceDate,
        Price,
        [Customer ID],
        Country,
        CASE 
            WHEN Quantity < 0 THEN 1 
            ELSE 0 
        END AS is_return,
        Quantity * Price AS extended_amount
    FROM [Portfolio_Project]..['Year 2009-2010$']  -- Proper 3-part naming
    WHERE 1=1
        AND [Customer ID] IS NOT NULL  
        AND Quantity != 0  
        AND Price > 0  
        AND Invoice NOT LIKE 'C%'  
        AND Invoice NOT LIKE 'TEST%'
        AND Invoice NOT LIKE 'A%'
),
customer_first_purchase AS (
    SELECT 
        [Customer ID],
        MIN(InvoiceDate) AS first_purchase_date,
        DATEFROMPARTS(
            YEAR(MIN(InvoiceDate)), 
            MONTH(MIN(InvoiceDate)), 
            1
        ) AS cohort_month
    FROM cleaned_data
    WHERE is_return = 0  
    GROUP BY [Customer ID]
),
enriched_data AS (
    SELECT 
        cd.*,
        cfp.first_purchase_date,
        cfp.cohort_month,
        DATEDIFF(MONTH, cfp.first_purchase_date, cd.InvoiceDate) AS cohort_index,
        CASE 
            WHEN cd.is_return = 1 THEN -1 * (cd.abs_quantity * cd.Price)
            ELSE cd.abs_quantity * cd.Price
        END AS total_sale_amount,
        cd.abs_quantity * cd.Price AS gross_sale_amount
    FROM cleaned_data cd
    LEFT JOIN customer_first_purchase cfp
        ON cd.[Customer ID] = cfp.[Customer ID]
)

-- FINAL SELECT (No ORDER BY in views!)
SELECT 
    Invoice,
    StockCode,
    Description,
    Quantity,
    abs_quantity,
    InvoiceDate,
    Price,
    [Customer ID],
    Country,
    is_return,
    total_sale_amount,
    gross_sale_amount,
    first_purchase_date,
    cohort_month,
    cohort_index,
    CASE 
        WHEN cohort_index = 0 THEN 'New Customer'
        WHEN cohort_index > 0 THEN 'Returning Customer'
        ELSE 'Error' 
    END AS customer_type,
    DATEFROMPARTS(YEAR(InvoiceDate), MONTH(InvoiceDate), 1) AS purchase_month
FROM enriched_data
WHERE cohort_index IS NOT NULL
-- REMOVED: ORDER BY [Customer ID], InvoiceDate; -- Views cannot have ORDER BY
GO


-- To confirm this, using just top ten records
SELECT TOP 10 * FROM vw_ecommerce_visualization;
GO

-- Test 2: Check data quality
SELECT 
    COUNT(*) AS total_rows,
    MIN(InvoiceDate) AS earliest_date,
    MAX(InvoiceDate) AS latest_date,
    SUM(total_sale_amount) AS net_sales
FROM vw_ecommerce_visualization;
GO

SELECT *
From vw_ecommerce_visualization


