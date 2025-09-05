CREATE TABLE Users (
    UserID INT PRIMARY KEY AUTO_INCREMENT,
    Name VARCHAR(100) NOT NULL,
    Email VARCHAR(150) NOT NULL UNIQUE,
    Role ENUM('Admin', 'Vendor', 'Customer') NOT NULL
);
 
CREATE TABLE Vendors (
    VendorID INT PRIMARY KEY AUTO_INCREMENT,
    UserID INT NOT NULL,
    CompanyName VARCHAR(200) NOT NULL,
    Rating DECIMAL(3,2) DEFAULT NULL,
    FOREIGN KEY (UserID) REFERENCES Users(UserID)
);
 
CREATE TABLE Products (
    ProductID INT PRIMARY KEY AUTO_INCREMENT,
    VendorID INT NOT NULL,
    Name VARCHAR(200) NOT NULL,
    Price DECIMAL(10,2) NOT NULL,
    StockQty INT NOT NULL DEFAULT 0,
    Category VARCHAR(100) NOT NULL,
    FOREIGN KEY (VendorID) REFERENCES Vendors(VendorID)
);
 
CREATE TABLE Orders (
    OrderID INT PRIMARY KEY AUTO_INCREMENT,
    CustomerID INT NOT NULL,
    OrderDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Status ENUM('Placed', 'Shipped', 'Delivered', 'Cancelled', 'Returned') NOT NULL DEFAULT 'Placed',
    FOREIGN KEY (CustomerID) REFERENCES Users(UserID)
);
 
CREATE TABLE OrderItems (
    OrderItemID INT PRIMARY KEY AUTO_INCREMENT,
    OrderID INT NOT NULL,
    ProductID INT NOT NULL,
    Quantity INT NOT NULL,
    ItemPrice DECIMAL(10,2) NOT NULL,
    FOREIGN KEY (OrderID) REFERENCES Orders(OrderID),
    FOREIGN KEY (ProductID) REFERENCES Products(ProductID)
);
 
CREATE TABLE Payments (
    PaymentID INT PRIMARY KEY AUTO_INCREMENT,
    OrderID INT NOT NULL,
    Amount DECIMAL(10,2) NOT NULL,
    Method VARCHAR(50) NOT NULL, 
    Status ENUM('Pending', 'Completed', 'Failed', 'Refunded') NOT NULL DEFAULT 'Pending',
    FOREIGN KEY (OrderID) REFERENCES Orders(OrderID)
);
 
DROP TABLE IF EXISTS Reviews;

CREATE TABLE Reviews (
    ReviewID INT PRIMARY KEY AUTO_INCREMENT,
    ProductID INT,
    CustomerID INT,
    Rating INT CHECK (Rating BETWEEN 1 AND 5),
    Comment TEXT,
    ReviewDate DATE,
    FOREIGN KEY (ProductID) REFERENCES Products(ProductID),
    FOREIGN KEY (CustomerID) REFERENCES Users(UserID)
);
 
CREATE TABLE Commissions (
    CommissionID INT PRIMARY KEY AUTO_INCREMENT,
    VendorID INT NOT NULL,
    Month DATE NOT NULL, 
    TotalSales DECIMAL(15,2) NOT NULL,
    CommissionAmount DECIMAL(15,2) NOT NULL,
    FOREIGN KEY (VendorID) REFERENCES Vendors(VendorID),
    UNIQUE (VendorID, Month)
);
 
CREATE TABLE AuditLog (
    LogID INT PRIMARY KEY AUTO_INCREMENT,
    UserID INT NOT NULL,
    Action VARCHAR(100) NOT NULL,     
    TableAffected VARCHAR(100) NOT NULL,
    Timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (UserID) REFERENCES Users(UserID)
);
 
INSERT INTO Users (Name, Email, Role) VALUES
('Admin User', 'admin@example.com', 'Admin'),
('Vendor User', 'vendor@example.com', 'Vendor'),
('Customer One', 'customer1@example.com', 'Customer'),
('Customer Two', 'customer2@example.com', 'Customer');
 
INSERT INTO Vendors (UserID, CompanyName, Rating) VALUES
(2, 'Awesome Electronics', 4.7);
 
INSERT INTO Products (VendorID, Name, Price, StockQty, Category) VALUES
(1, 'Smartphone X', 699.99, 30, 'Electronics'),
(1, 'Wireless Earbuds', 149.99, 100, 'Electronics'),
(1, 'Charging Cable', 9.99, 200, 'Accessories');
 
INSERT INTO Orders (CustomerID, OrderDate, Status) VALUES
(3, '2025-09-01 08:00:00', 'Placed'),
(4, '2025-09-02 09:30:00', 'Shipped');
 
INSERT INTO OrderItems (OrderID, ProductID, Quantity, ItemPrice) VALUES
(1, 1, 1, 699.99),
(1, 3, 2, 9.99),
(2, 2, 1, 149.99);
 
INSERT INTO Payments (OrderID, Amount, Method, Status) VALUES
(1, 719.97, 'Credit Card', 'Completed'),
(2, 149.99, 'PayPal', 'Pending');
 
INSERT INTO Reviews (ProductID, CustomerID, Rating, Comment) VALUES
(1, 3, 5, 'Love this phone! Highly recommend.'),
(2, 4, 4, 'Good sound, comfortable fit.');
 
INSERT INTO Commissions (VendorID, Month, TotalSales, CommissionAmount) VALUES
(1, '2025-09-01', 10000.00, 1000.00);
 
INSERT INTO AuditLog (UserID, Action, TableAffected) VALUES
(1, 'Created Vendor User', 'Users'),
(2, 'Added product Smartphone X', 'Products'),
(3, 'Placed order #1', 'Orders');

-- STORED PROCEDURE
DELIMITER $$
 
CREATE PROCEDURE PlaceOrder (
    IN p_CustomerID INT,
    IN p_ProductID INT,
    IN p_Quantity INT
)
BEGIN
    DECLARE v_StockQty INT;
    DECLARE v_ItemPrice DECIMAL(10,2);
    DECLARE v_OrderID INT;
 
    SELECT StockQty, Price INTO v_StockQty, v_ItemPrice FROM Products WHERE ProductID = p_ProductID;
 
    IF v_StockQty < p_Quantity THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient stock';
    ELSE
        START TRANSACTION;
 
        INSERT INTO Orders (CustomerID) VALUES (p_CustomerID);
        SET v_OrderID = LAST_INSERT_ID();
 
        INSERT INTO OrderItems (OrderID, ProductID, Quantity, ItemPrice) 
        VALUES (v_OrderID, p_ProductID, p_Quantity, v_ItemPrice);
 
        UPDATE Products SET StockQty = StockQty - p_Quantity WHERE ProductID = p_ProductID;
 
        INSERT INTO AuditLog (UserID, Action, TableAffected)
        VALUES (p_CustomerID, CONCAT('Placed order ID ', v_OrderID, ' for product ID ', p_ProductID), 'Orders');
 
        COMMIT;
    END IF;
END$$
 
DELIMITER ;
CALL PlaceOrder(3, 1, 2);
SELECT * FROM Orders WHERE CustomerID = 3 ORDER BY OrderDate DESC LIMIT 1;
SELECT ProductID, StockQty FROM Products WHERE ProductID = 1;

DELIMITER $$
 
CREATE PROCEDURE CalculateCommission (
    IN p_VendorID INT,
    IN p_Month DATE
)
BEGIN
    DECLARE v_TotalSales DECIMAL(15,2);
    DECLARE v_Commission DECIMAL(15,2);
 
    START TRANSACTION;
 
    SELECT IFNULL(SUM(oi.Quantity * oi.ItemPrice), 0) INTO v_TotalSales
    FROM OrderItems oi
    JOIN Products p ON oi.ProductID = p.ProductID
    JOIN Orders o ON oi.OrderID = o.OrderID
    WHERE p.VendorID = p_VendorID
      AND DATE_FORMAT(o.OrderDate, '%Y-%m-01') = p_Month
      AND o.Status NOT IN ('Cancelled', 'Returned');
 
    SET v_Commission = v_TotalSales * 0.10; 
    INSERT INTO Commissions (VendorID, Month, TotalSales, CommissionAmount)
    VALUES (p_VendorID, p_Month, v_TotalSales, v_Commission)
    ON DUPLICATE KEY UPDATE
      TotalSales = v_TotalSales,
      CommissionAmount = v_Commission;
 
    COMMIT;
END$$
 
DELIMITER ;
CALL CalculateCommission(1, '2025-09-01');
SELECT * FROM Commissions WHERE VendorID = 1 AND Month = '2025-09-01';

DELIMITER $$
 
CREATE PROCEDURE AddReview (
    IN p_CustomerID INT,
    IN p_ProductID INT,
    IN p_Rating INT,
    IN p_Comment TEXT
)
BEGIN
    DECLARE v_Purchased INT;
 
    SELECT COUNT(*) INTO v_Purchased
    FROM Orders o
    JOIN OrderItems oi ON o.OrderID = oi.OrderID
    WHERE o.CustomerID = p_CustomerID
      AND oi.ProductID = p_ProductID
      AND o.Status NOT IN ('Cancelled', 'Returned');
 
    IF v_Purchased = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer has not purchased this product';
    ELSE
        INSERT INTO Reviews (ProductID, CustomerID, Rating, Comment) 
        VALUES (p_ProductID, p_CustomerID, p_Rating, p_Comment);
    END IF;
END$$
 
DELIMITER ;
CALL AddReview(3, 1, 5, 'Great product!');
CALL AddReview(4, 3, 4, 'Nice item');
SELECT * FROM Reviews WHERE ProductID = 1 ;
 
 -- trigger
 DELIMITER $$
 
CREATE TRIGGER trg_OrderItems_Insert BEFORE INSERT ON OrderItems
FOR EACH ROW
BEGIN
    DECLARE v_StockQty INT;
 
    SELECT StockQty INTO v_StockQty FROM Products WHERE ProductID = NEW.ProductID FOR UPDATE;
 
    IF v_StockQty < NEW.Quantity THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient stock for product';
    END IF;
 
END$$
 
DELIMITER ;
 INSERT INTO OrderItems (OrderID, ProductID, Quantity, ItemPrice) VALUES (1, 1, 1, 699.99);
 
 DELIMITER $$
 
CREATE TRIGGER trg_Products_Update AFTER UPDATE ON Products
FOR EACH ROW
BEGIN
    DECLARE v_UserRole ENUM('Admin', 'Vendor', 'Customer');
    DECLARE v_UserID INT;
 
    SET v_UserID = @current_user_id;
 
    IF v_UserID IS NOT NULL THEN
        SELECT Role INTO v_UserRole FROM Users WHERE UserID = v_UserID;
 
        IF v_UserRole IN ('Admin', 'Vendor') THEN
            INSERT INTO AuditLog (UserID, Action, TableAffected)
            VALUES (v_UserID, CONCAT('Updated product ID ', NEW.ProductID), 'Products');
        END IF;
    END IF;
END$$
 
DELIMITER ;
SET @current_user_id = 2; 
UPDATE Products SET Price = Price + 10 WHERE ProductID = 1;
SELECT * FROM AuditLog WHERE TableAffected = 'Products';

DELIMITER $$
 
CREATE TRIGGER trg_Reviews_Insert AFTER INSERT ON Reviews
FOR EACH ROW
BEGIN
    DECLARE v_AvgRating DECIMAL(3,2);
 
    SELECT ROUND(AVG(Rating), 2) INTO v_AvgRating FROM Reviews WHERE ProductID = NEW.ProductID;
 
    UPDATE Products SET Rating = v_AvgRating WHERE ProductID = NEW.ProductID;
END$$
 
DELIMITER ;
INSERT INTO Reviews (ProductID, CustomerID, Rating, Comment) VALUES (1, 3, 4, 'Good quality');
SELECT ProductID, Rating FROM Reviews;



-- TRANSACTION

DELIMITER $$
 
CREATE PROCEDURE PlaceOrderWithPayment (

    IN p_CustomerID INT,

    IN p_ProductID INT,

    IN p_Quantity INT,

    IN p_PaymentAmount DECIMAL(10,2),

    IN p_PaymentMethod VARCHAR(50)

)

BEGIN

    DECLARE v_ItemPrice DECIMAL(10,2);

    DECLARE v_OrderID INT;
 
    START TRANSACTION;
 
    IF (SELECT StockQty FROM Products WHERE ProductID = p_ProductID) < p_Quantity THEN

        ROLLBACK;

        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient stock';

    ELSE

        INSERT INTO Orders (CustomerID) VALUES (p_CustomerID);

        SET v_OrderID = LAST_INSERT_ID();
 
        INSERT INTO OrderItems (OrderID, ProductID, Quantity, ItemPrice)

        VALUES (v_OrderID, p_ProductID, p_Quantity, (SELECT Price FROM Products WHERE ProductID = p_ProductID));
 
        INSERT INTO Payments (OrderID, Amount, Method, Status)

        VALUES (v_OrderID, p_PaymentAmount, p_PaymentMethod, 'Completed');
 
        INSERT INTO AuditLog (UserID, Action, TableAffected)

        VALUES (p_CustomerID, CONCAT('Placed order ID ', v_OrderID, ' and payment'), 'Orders');
 
        COMMIT;

    END IF;

END$$
 
DELIMITER ;
 
 
DELIMITER $$
 
CREATE PROCEDURE CalculateCommission (

    IN p_VendorID INT,

    IN p_Month DATE

)

BEGIN

    DECLARE v_TotalSales DECIMAL(15,2);

    DECLARE v_Commission DECIMAL(15,2);

    DECLARE v_StartDate DATE;

    DECLARE v_EndDate DATE;
 
    SET v_StartDate = DATE_FORMAT(p_Month, '%Y-%m-01');

    SET v_EndDate = DATE_ADD(v_StartDate, INTERVAL 1 MONTH);
 
    START TRANSACTION;
 
    SELECT IFNULL(SUM(oi.Quantity * oi.ItemPrice), 0) INTO v_TotalSales

    FROM OrderItems oi

    JOIN Products p ON oi.ProductID = p.ProductID

    JOIN Orders o ON oi.OrderID = o.OrderID

    WHERE p.VendorID = p_VendorID

      AND o.OrderDate >= v_StartDate AND o.OrderDate < v_EndDate

      AND o.Status NOT IN ('Cancelled', 'Returned');
 
    SET v_Commission = v_TotalSales * 0.10;
 
    INSERT INTO Commissions (VendorID, Month, TotalSales, CommissionAmount)

    VALUES (p_VendorID, v_StartDate, v_TotalSales, v_Commission)

    ON DUPLICATE KEY UPDATE TotalSales = v_TotalSales, CommissionAmount = v_Commission;
 
    COMMIT;

END$$
 
DELIMITER ;
 
CREATE TABLE Reviews (

    ReviewID INT PRIMARY KEY AUTO_INCREMENT,

    ProductID INT NOT NULL,

    CustomerID INT NOT NULL,

    Rating INT NOT NULL, 

    Comment TEXT,

    ReviewDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (ProductID) REFERENCES Products(ProductID),

    FOREIGN KEY (CustomerID) REFERENCES Users(UserID)

);
 
-- Joins

SELECT p.ProductID, p.Name, SUM(oi.Quantity * oi.ItemPrice) AS TotalSales

FROM OrderItems oi

JOIN Products p ON oi.ProductID = p.ProductID

JOIN Orders o ON oi.OrderID = o.OrderID

WHERE o.Status NOT IN ('Cancelled', 'Returned')

GROUP BY p.ProductID, p.Name

ORDER BY TotalSales DESC

LIMIT 5;
 
SELECT v.VendorID, v.CompanyName,

       DATE_FORMAT(o.OrderDate, '%Y-%m') AS Month,

       SUM(oi.Quantity * oi.ItemPrice) AS MonthlySales,

       IFNULL(c.CommissionAmount, 0) AS Commission

FROM Vendors v

LEFT JOIN Products p ON v.VendorID = p.VendorID

LEFT JOIN OrderItems oi ON p.ProductID = oi.ProductID

LEFT JOIN Orders o ON oi.OrderID = o.OrderID AND o.Status NOT IN ('Cancelled', 'Returned')

LEFT JOIN Commissions c ON v.VendorID = c.VendorID AND DATE_FORMAT(c.Month, '%Y-%m') = DATE_FORMAT(o.OrderDate, '%Y-%m')

GROUP BY v.VendorID, Month

ORDER BY v.VendorID, Month;
 
SELECT u.UserID, u.Name, COUNT(o.OrderID) AS TotalOrders, IFNULL(SUM(pym.Amount), 0) AS TotalSpent

FROM Users u

LEFT JOIN Orders o ON u.UserID = o.CustomerID

LEFT JOIN Payments pym ON o.OrderID = pym.OrderID AND pym.Status = 'Completed'

WHERE u.Role = 'Customer'

GROUP BY u.UserID, u.Name

ORDER BY TotalOrders DESC, TotalSpent DESC

LIMIT 10;
 
SELECT p.ProductID, p.Name, ROUND(AVG(r.Rating),2) AS AvgProductRating, v.VendorID, v.CompanyName

FROM Products p

JOIN Vendors v ON p.VendorID = v.VendorID

LEFT JOIN Reviews r ON p.ProductID = r.ProductID

GROUP BY p.ProductID, v.VendorID

ORDER BY AvgProductRating DESC;

 
