USE AdventureWorks2017
GO
WITH Inventory_Raw AS (
    SELECT
        ProductID,
        SUM(Quantity) AS TotalQuantity,
        MAX(ModifiedDate) AS LastStockUpdate,
        SUM(ReferenceOrderLineID) AS TotalValue
    FROM Production.TransactionHistory
    WHERE TransactionType IN ('P', 'S')
    GROUP BY ProductID
),
Recency_Category AS ( --nhập kho thường xuyên
    SELECT
        ProductID,
        DATEDIFF(DAY, LastStockUpdate, GETDATE()) AS RecencyDays,
        PERCENT_RANK() OVER (ORDER BY DATEDIFF(DAY, LastStockUpdate, GETDATE()) DESC) AS Percent_Rank_Recency,
        CASE
            WHEN PERCENT_RANK() OVER (ORDER BY DATEDIFF(DAY, LastStockUpdate, GETDATE()) DESC) <= 0.25 THEN 1
            WHEN PERCENT_RANK() OVER (ORDER BY DATEDIFF(DAY, LastStockUpdate, GETDATE()) DESC) <= 0.5 THEN 2
            WHEN PERCENT_RANK() OVER (ORDER BY DATEDIFF(DAY, LastStockUpdate, GETDATE()) DESC) <= 0.75 THEN 3
            ELSE 4
			--Độ gần đây, ngày gần nhất là 4, lâu nhất là 1 (vì rank giảm dần)
        END AS Recency
    FROM Inventory_Raw
),
Frequency_Category AS ( --tần suất bán
    SELECT
        ProductID,
        COUNT(TransactionID) AS FrequencyCount,
        PERCENT_RANK() OVER (ORDER BY COUNT(TransactionID) ASC) AS Percent_Rank_Frequency,
        CASE
            WHEN PERCENT_RANK() OVER (ORDER BY COUNT(TransactionID) ASC) <= 0.25 THEN 1
            WHEN PERCENT_RANK() OVER (ORDER BY COUNT(TransactionID) ASC) <= 0.5 THEN 2
            WHEN PERCENT_RANK() OVER (ORDER BY COUNT(TransactionID) ASC) <= 0.75 THEN 3
            ELSE 4
			--Tần suất, số lần ít nhất là 1, nhiều nhất là 4 (rank tăng dần)
        END AS Frequency
    FROM Production.TransactionHistory
    WHERE TransactionType IN ('P', 'S')
    GROUP BY ProductID
),
Monetary_Category AS ( --giá trị
    SELECT
        ProductID,
        TotalValue,
        PERCENT_RANK() OVER (ORDER BY TotalValue ASC) AS Percent_Rank_Monetary,
        CASE
            WHEN PERCENT_RANK() OVER (ORDER BY TotalValue ASC) <= 0.25 THEN 1
            WHEN PERCENT_RANK() OVER (ORDER BY TotalValue ASC) <= 0.5 THEN 2
            WHEN PERCENT_RANK() OVER (ORDER BY TotalValue ASC) <= 0.75 THEN 3
            ELSE 4
			--Giá trị, nhỏ nhất là 1, cao nhất là 4 (rank tăng dần)
        END AS Monetary
    FROM Inventory_Raw
),
Final AS (
    SELECT
        r.ProductID,
		p.Name AS ProductName,
        --r.RecencyDays,
        r.Recency,
        --f.FrequencyCount,
        f.Frequency,
        --m.TotalValue,
        m.Monetary,
        CONCAT(r.Recency, f.Frequency, m.Monetary) AS InventoryRFM
    FROM Recency_Category r
    JOIN Frequency_Category f ON r.ProductID = f.ProductID
    JOIN Monetary_Category m ON r.ProductID = m.ProductID
	JOIN Production.Product p ON r.ProductID = p.ProductID
)
SELECT *,
    CASE
        WHEN InventoryRFM = '444' THEN 'Fast Moving, High Value, Frequently Updated'
        WHEN InventoryRFM LIKE '4%4' THEN 'Obsolete or Non-Moving, High Value'
        WHEN InventoryRFM LIKE '441' 
			OR InventoryRFM LIKE '442' 
			OR InventoryRFM LIKE '443' THEN 'Frequent Moving, Medium Value, Recently Updated'
        WHEN InventoryRFM LIKE '144' OR InventoryRFM LIKE '244' THEN 'NOT Recently Updated, High Value'
		WHEN InventoryRFM LIKE '11%' THEN 'Need to clear stock'
        WHEN InventoryRFM LIKE '1%' THEN 'Very Obsolete or Low Activity, Low Frequency'
        WHEN InventoryRFM LIKE '2%' OR InventoryRFM LIKE '3%' THEN 'Moderate Frequency, Low Recency'
        ELSE 'Moderate'
    END AS InventoryCategory
FROM Final
ORDER BY ProductID

--Top 10 khách hàng có tổng doanh số lớn nhất trong năm 2014
SELECT TOP 10 
c.CustomerID, 
p.FirstName + ' ' + p.LastName AS FullName, 
SUM(s.TotalDue) AS TotalSales
FROM Sales.SalesOrderHeader s
JOIN Sales.Customer c ON s.CustomerID = c.CustomerID
JOIN Person.Person p ON c.PersonID = p.BusinessEntityID
WHERE YEAR(s.OrderDate) = 2014
GROUP BY c.CustomerID, p.FirstName, p.LastName
ORDER BY TotalSales DESC;

--
SELECT TOP 5 
p.Name AS ProductName, 
SUM(s.OrderQty) AS TotalQuantity
FROM Sales.SalesOrderDetail s
JOIN Production.Product p ON s.ProductID = p.ProductID
JOIN Sales.SalesOrderHeader h ON s.SalesOrderID = h.SalesOrderID
WHERE YEAR(h.OrderDate) = 2014
GROUP BY p.Name
ORDER BY TotalQuantity DESC;

--
SELECT 
'2011-2012' AS YearFromTo,
COUNT(DISTINCT CustomerID) AS RetainedCustomers
FROM Sales.SalesOrderHeader
WHERE YEAR(OrderDate) = 2011
AND CustomerID IN (
	SELECT DISTINCT CustomerID 
    FROM Sales.SalesOrderHeader 
    WHERE YEAR(OrderDate) = 2012)

UNION ALL

SELECT 
'2012-2013' AS YearFromTo,
COUNT(DISTINCT CustomerID) AS RetainedCustomers
FROM Sales.SalesOrderHeader
WHERE YEAR(OrderDate) = 2012
AND CustomerID IN (
	SELECT DISTINCT CustomerID 
    FROM Sales.SalesOrderHeader 
    WHERE YEAR(OrderDate) = 2013)

UNION ALL

SELECT 
'2013-2014' AS YearFromTo,
COUNT(DISTINCT CustomerID) AS RetainedCustomers
FROM Sales.SalesOrderHeader
WHERE YEAR(OrderDate) = 2013
AND CustomerID IN (
	SELECT DISTINCT CustomerID 
    FROM Sales.SalesOrderHeader 
    WHERE YEAR(OrderDate) = 2014)
		--

		--



SELECT TOP 10 
e.BusinessEntityID AS EmployeeID, 
p.FirstName + ' ' + p.LastName AS FullName, 
SUM(s.TotalDue) AS TotalSales
FROM Sales.SalesOrderHeader s
JOIN HumanResources.Employee e ON s.SalesPersonID = e.BusinessEntityID
JOIN Person.Person p ON e.BusinessEntityID = p.BusinessEntityID
GROUP BY e.BusinessEntityID, p.FirstName, p.LastName
ORDER BY TotalSales DESC;

	--
SELECT TOP 20 
v.Name AS VendorName, 
COUNT(pv.ProductID) AS ProductCount
FROM Purchasing.Vendor v
JOIN Purchasing.ProductVendor pv ON v.BusinessEntityID = pv.BusinessEntityID
GROUP BY v.Name
ORDER BY ProductCount DESC

--
SELECT 
    pc.Name AS CategoryName, 
    SUM(s.LineTotal) AS TotalSales
FROM 
    Production.ProductCategory pc
JOIN 
    Production.ProductSubcategory psc ON pc.ProductCategoryID = psc.ProductCategoryID
JOIN 
    Production.Product p ON p.ProductSubcategoryID = psc.ProductSubcategoryID
JOIN 
    Sales.SalesOrderDetail s ON p.ProductID = s.ProductID
GROUP BY 
    pc.Name
ORDER BY 
    TotalSales DESC


SELECT 
YEAR(soh.OrderDate) AS OrderYear,
pc.Name AS ProductCategory,
SUM(sod.LineTotal) AS TotalSales
FROM Sales.SalesOrderHeader soh
JOIN Sales.SalesOrderDetail sod ON soh.SalesOrderID = sod.SalesOrderID
JOIN Production.Product p ON sod.ProductID = p.ProductID
JOIN Production.ProductSubcategory ps ON p.ProductSubcategoryID = ps.ProductSubcategoryID
JOIN Production.ProductCategory pc ON ps.ProductCategoryID = pc.ProductCategoryID
WHERE soh.OrderDate IS NOT NULL
GROUP BY pc.Name, YEAR(soh.OrderDate)
ORDER BY pc.Name, OrderYear

--
SELECT 
YEAR(OrderDate) AS OrderYear,
MONTH(OrderDate) AS OrderMonth,
AVG(DATEDIFF(DAY, OrderDate, ShipDate)) AS AvgProcessingTime
FROM Sales.SalesOrderHeader
WHERE ShipDate IS NOT NULL -- Chỉ tính những đơn hàng đã được vận chuyển
GROUP BY YEAR(OrderDate), MONTH(OrderDate)
ORDER BY OrderYear, OrderMonth


-- Thời gian trung bình xử lý đơn hàng cho năm 2013
SELECT 
    '2013' AS OrderYear,
    MONTH(OrderDate) AS OrderMonth,
    AVG(DATEDIFF(DAY, OrderDate, ShipDate)) AS AvgProcessingTime
FROM 
    Sales.SalesOrderHeader
WHERE 
    YEAR(OrderDate) = 2013 AND ShipDate IS NOT NULL
GROUP BY 
    MONTH(OrderDate)

UNION ALL

-- Thời gian trung bình xử lý đơn hàng cho năm 2014
SELECT 
    '2014' AS OrderYear,
    MONTH(OrderDate) AS OrderMonth,
    AVG(DATEDIFF(DAY, OrderDate, ShipDate)) AS AvgProcessingTime
FROM 
    Sales.SalesOrderHeader
WHERE 
    YEAR(OrderDate) = 2011 AND ShipDate IS NOT NULL
GROUP BY 
    MONTH(OrderDate)

UNION ALL

-- Thời gian trung bình xử lý đơn hàng cho năm 2015
SELECT 
    '2015' AS OrderYear,
    MONTH(OrderDate) AS OrderMonth,
    AVG(DATEDIFF(DAY, OrderDate, ShipDate)) AS AvgProcessingTime
FROM 
    Sales.SalesOrderHeader
WHERE 
    YEAR(OrderDate) = 2012 AND ShipDate IS NOT NULL
GROUP BY 
    MONTH(OrderDate)

ORDER BY 
    OrderYear, OrderMonth;


DECLARE @StartYear INT = 2011;
DECLARE @EndYear INT = 2014;

SELECT 
YEAR(OrderDate) AS OrderYear,
MONTH(OrderDate) AS OrderMonth,
AVG(CAST(DATEDIFF(DAY, OrderDate, ShipDate) AS FLOAT)) AS AvgProcessingTime
FROM Sales.SalesOrderHeader
WHERE 
YEAR(OrderDate) BETWEEN @StartYear AND @EndYear
AND ShipDate IS NOT NULL
GROUP BY YEAR(OrderDate), MONTH(OrderDate)
ORDER BY OrderYear, OrderMonth;



--
SELECT 
p.ProductID, 
p.Name AS ProductName,
v.Name AS VendorName
FROM Production.Product p
LEFT JOIN Purchasing.ProductVendor pv ON p.ProductID = pv.ProductID
LEFT JOIN Purchasing.Vendor v ON pv.BusinessEntityID = v.BusinessEntityID
WHERE NOT EXISTS (
    SELECT 1 
    FROM Sales.SalesOrderDetail s 
    WHERE s.ProductID = p.ProductID
)
/*Mountain Works (30sp)
Bergeron Off-Roads (24sp)
Cruger Bike (23sp) Company (23sp)
Norstan Bike Hut (23sp)
Aurora Bike Center (19sp)*/



SELECT TOP 10
c.CustomerID, 
p.FirstName + ' ' + p.LastName AS FullName,
COUNT(s.SalesOrderID) AS OrderCount
FROM Sales.SalesOrderHeader s
JOIN Sales.Customer c ON s.CustomerID = c.CustomerID
JOIN Person.Person p ON c.PersonID = p.BusinessEntityID
GROUP BY c.CustomerID, (p.FirstName + ' ' + p.LastName)
ORDER BY OrderCount DESC

SELECT TOP 10
    p.Name AS ProductName, 
    SUM(sod.OrderQty) AS TotalSold
FROM Sales.SalesOrderDetail sod
JOIN Production.Product p ON sod.ProductID = p.ProductID
JOIN Sales.SalesOrderHeader soh ON sod.SalesOrderID = soh.SalesOrderID
WHERE soh.Status = 5
GROUP BY p.Name
ORDER BY TotalSold DESC


--


SELECT 
    r.OrderYear,
    r.TotalRevenue,
    c.TotalCost,
    (r.TotalRevenue - c.TotalCost) AS NetProfit
FROM 
    (SELECT 
        YEAR(soh.OrderDate) AS OrderYear,
        SUM(soh.Subtotal) AS TotalRevenue
    FROM 
        Sales.SalesOrderHeader soh
    WHERE 
        soh.Status = 5
    GROUP BY 
        YEAR(soh.OrderDate)) r
JOIN 
    (SELECT 
        YEAR(soh.OrderDate) AS OrderYear,
        SUM(sod.LineTotal) AS TotalCost
    FROM 
        Sales.SalesOrderHeader soh
    JOIN 
        Sales.SalesOrderDetail sod ON soh.SalesOrderID = sod.SalesOrderID
    WHERE 
        soh.Status = 5
    GROUP BY 
        YEAR(soh.OrderDate)) c
ON r.OrderYear = c.OrderYear
ORDER BY r.OrderYear;

SELECT 
r.OrderYear,
r.TotalRevenue,
c.TotalCost,
(r.TotalRevenue - c.TotalCost) AS NetProfit
FROM (SELECT 
	YEAR(soh.OrderDate) AS OrderYear,
	SUM(soh.Subtotal) AS TotalRevenue
    FROM Sales.SalesOrderHeader soh
    WHERE soh.Status = 5 -- Đơn hàng đã giao
    GROUP BY YEAR(soh.OrderDate)) r
JOIN 
    (SELECT 
    YEAR(soh.OrderDate) AS OrderYear,
    SUM(sod.OrderQty * p.StandardCost) AS TotalCost -- Tính chi phí bằng cách lấy số lượng x với giá vốn hàng bán (StandardCost)
    FROM Sales.SalesOrderHeader soh
    JOIN 
        Sales.SalesOrderDetail sod ON soh.SalesOrderID = sod.SalesOrderID
    JOIN 
        Production.Product p ON sod.ProductID = p.ProductID
    WHERE 
        soh.Status = 5 -- Đơn hàng đã giao
    GROUP BY 
        YEAR(soh.OrderDate)) c
ON r.OrderYear = c.OrderYear
ORDER BY r.OrderYear;




-- Tính tổng doanh số của toàn công ty trong năm 2014
WITH TotalCompanyRevenue AS (
    SELECT 
        SUM(soh.SubTotal) AS TotalRevenue
    FROM 
        Sales.SalesOrderHeader soh
    WHERE 
        YEAR(soh.OrderDate) = 2014
),

-- Tính tổng doanh số của mỗi khách hàng trong năm 2014
CustomerRevenue AS (
    SELECT 
        soh.CustomerID,
        SUM(soh.SubTotal) AS CustomerRevenue
    FROM 
        Sales.SalesOrderHeader soh
    WHERE 
        YEAR(soh.OrderDate) = 2014
    GROUP BY 
        soh.CustomerID
),

-- Lấy Top 10 khách hàng có doanh số cao nhất trong năm 2014
Top10Customers AS (
    SELECT 
        CustomerID,
        CustomerRevenue,
        RANK() OVER (ORDER BY CustomerRevenue DESC) AS Rank
    FROM 
        CustomerRevenue
    WHERE 
        CustomerRevenue > 0
    AND RANK() OVER (ORDER BY CustomerRevenue DESC) <= 10
)

-- Tính phần trăm doanh số của mỗi khách hàng
SELECT 
    c.CustomerID,
    c.CustomerRevenue,
    tc.TotalRevenue,
    (c.CustomerRevenue / tc.TotalRevenue) * 100 AS RevenuePercentage
FROM 
    Top10Customers c
CROSS JOIN 
    TotalCompanyRevenue tc
ORDER BY 
    c.CustomerRevenue DESC;

SELECT
YEAR(soh.OrderDate) AS OrderYear,
p.Name AS ProductName,
SUM(sod.LineTotal) AS TotalSales
FROM Sales.SalesOrderHeader soh
JOIN Sales.SalesOrderDetail sod ON soh.SalesOrderID = sod.SalesOrderID
JOIN Production.Product p ON sod.ProductID = p.ProductID
WHERE soh.OrderDate IS NOT NULL
GROUP BY YEAR(soh.OrderDate), p.Name
ORDER BY OrderYear, TotalSales DESC

SELECT 
c.CustomerID, 
p.FirstName + ' ' + p.LastName AS CustomerName, 
MAX(soh.OrderDate) AS LastOrderDate
FROM Sales.Customer c
JOIN Sales.SalesOrderHeader soh ON c.CustomerID = soh.CustomerID
JOIN Person.Person p ON c.CustomerID = p.BusinessEntityID
GROUP BY c.CustomerID, p.FirstName, p.LastName
HAVING DATEDIFF(DAY, MAX(soh.OrderDate), GETDATE()) > 365
ORDER BY LastOrderDate


WITH RankedProducts AS (
    SELECT 
    YEAR(soh.OrderDate) AS OrderYear,
    p.Name AS ProductName,
    SUM(sod.LineTotal) AS TotalSales,
    ROW_NUMBER() OVER (PARTITION BY YEAR(soh.OrderDate) ORDER BY SUM(sod.LineTotal) DESC) AS Rank
    FROM Sales.SalesOrderHeader soh
    JOIN Sales.SalesOrderDetail sod ON soh.SalesOrderID = sod.SalesOrderID
    JOIN Production.Product p ON sod.ProductID = p.ProductID
    WHERE soh.OrderDate IS NOT NULL
    GROUP BY YEAR(soh.OrderDate), p.Name
)
SELECT 
OrderYear,
ProductName,
TotalSales
FROM RankedProducts
WHERE Rank <= 5
ORDER BY OrderYear, Rank;

WITH RankedProducts AS (
    SELECT 
        YEAR(soh.OrderDate) AS OrderYear,
        p.Name AS ProductName,
        pc.Name AS ProductCategory,  -- Thêm thông tin category của sản phẩm
        SUM(sod.LineTotal) AS TotalSales,
        ROW_NUMBER() OVER (PARTITION BY YEAR(soh.OrderDate) ORDER BY SUM(sod.LineTotal) DESC) AS Rank
    FROM 
        Sales.SalesOrderHeader soh
    JOIN 
        Sales.SalesOrderDetail sod ON soh.SalesOrderID = sod.SalesOrderID
    JOIN 
        Production.Product p ON sod.ProductID = p.ProductID
    JOIN
        Production.ProductCategory pc ON p.ProductSubcategoryID = pc.ProductCategoryID  -- Tham gia bảng ProductCategory để lấy Category
    WHERE 
        soh.OrderDate IS NOT NULL
    GROUP BY 
        YEAR(soh.OrderDate), p.Name, pc.Name
)
SELECT 
    OrderYear,
    ProductName,
    ProductCategory,  -- Thêm category vào phần select
    TotalSales
FROM 
    RankedProducts
WHERE 
    Rank <= 10
ORDER BY 
    OrderYear, Rank;


--lơi nhụa
SELECT 
YEAR(soh.OrderDate) AS Year,
SUM(sod.LineTotal) AS TotalSales,  -- Tổng doanh thu (LineTotal là giá trị đơn hàng)
SUM(p.StandardCost * sod.OrderQty) AS TotalCost,  -- Tổng chi phí sản phẩm (StandardCost * OrderQty)
SUM(sod.LineTotal) - SUM(p.StandardCost * sod.OrderQty) AS NetProfit  -- Lợi nhuận ròng
FROM Sales.SalesOrderHeader soh
JOIN Sales.SalesOrderDetail sod ON soh.SalesOrderID = sod.SalesOrderID
JOIN Production.Product p ON sod.ProductID = p.ProductID
WHERE YEAR(soh.OrderDate) BETWEEN 2011 AND 2014  -- Tính lợi nhuận từ năm 2011 đến 2014
GROUP BY YEAR(soh.OrderDate)
ORDER BY YEAR(soh.OrderDate);


--

SELECT 
'2011-2012' AS YearFromTo,
COUNT(DISTINCT CustomerID) AS RetainedCustomers
FROM Sales.SalesOrderHeader
WHERE YEAR(OrderDate) = 2011
AND CustomerID IN (
	SELECT DISTINCT CustomerID 
    FROM Sales.SalesOrderHeader 
    WHERE YEAR(OrderDate) = 2012)

UNION ALL

SELECT 
'2012-2013' AS YearFromTo,
COUNT(DISTINCT CustomerID) AS RetainedCustomers
FROM Sales.SalesOrderHeader
WHERE YEAR(OrderDate) = 2012
AND CustomerID IN (
	SELECT DISTINCT CustomerID 
    FROM Sales.SalesOrderHeader 
    WHERE YEAR(OrderDate) = 2013)

UNION ALL

SELECT 
'2013-2014' AS YearFromTo,
COUNT(DISTINCT CustomerID) AS RetainedCustomers
FROM Sales.SalesOrderHeader
WHERE YEAR(OrderDate) = 2013
AND CustomerID IN (
	SELECT DISTINCT CustomerID 
    FROM Sales.SalesOrderHeader 
    WHERE YEAR(OrderDate) = 2014)

SELECT 
a.Year,
COUNT(DISTINCT a.CustomerID) AS CustomersInYearN,
COUNT(DISTINCT b.CustomerID) AS RetainedCustomers,
(COUNT(DISTINCT b.CustomerID) * 1.0 / COUNT(DISTINCT a.CustomerID)) AS RetentionRate
FROM (SELECT DISTINCT CustomerID, YEAR(OrderDate) AS Year
     FROM Sales.SalesOrderHeader
     WHERE YEAR(OrderDate) = 2013) a  
LEFT JOIN (SELECT DISTINCT CustomerID, YEAR(OrderDate) AS Year
		 FROM Sales.SalesOrderHeader
		 WHERE YEAR(OrderDate) = 2014) b 
ON a.CustomerID = b.CustomerID
GROUP BY a.Year
ORDER BY a.Year;





