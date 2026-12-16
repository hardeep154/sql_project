-- =========================================================

-- BANKING MANAGEMENT SYSTEM

-- MySQL Project

-- =========================================================
 
-- =========================================================

-- 1. CREATE DATABASE

-- =========================================================
 
CREATE DATABASE IF NOT EXISTS BankingSystem;
 
USE BankingSystem;

drop database BankingSystem;
 
 
-- =========================================================

-- 2. CREATE CUSTOMER TABLE

-- =========================================================
 
CREATE TABLE Customer

(

    CustomerID INT PRIMARY KEY AUTO_INCREMENT,

    CustomerName VARCHAR(50) NOT NULL,

    Gender ENUM('Male', 'Female') NOT NULL,

    DOB DATE,

    Phone VARCHAR(15) UNIQUE,

    Email VARCHAR(100) UNIQUE,

    City VARCHAR(50),

    State VARCHAR(50),

    RegistrationDate DATE DEFAULT (CURRENT_DATE)

);
 
 
-- =========================================================

-- 3. CREATE BRANCH TABLE

-- =========================================================
 
CREATE TABLE Branch

(

    BranchID INT PRIMARY KEY AUTO_INCREMENT,

    BranchName VARCHAR(100) NOT NULL,

    IFSCCode VARCHAR(15) UNIQUE,

    City VARCHAR(50),

    State VARCHAR(50),

    ManagerName VARCHAR(50)

);
 
 
-- =========================================================

-- 4. CREATE EMPLOYEE TABLE

-- =========================================================
 
CREATE TABLE Employee

(

    EmployeeID INT PRIMARY KEY AUTO_INCREMENT,

    BranchID INT NOT NULL,

    EmployeeName VARCHAR(50),

    Designation VARCHAR(50),

    Salary DECIMAL(10,2),

    JoiningDate DATE,
 
    FOREIGN KEY (BranchID)

        REFERENCES Branch(BranchID)

);
 
 
-- =========================================================

-- 5. CREATE ACCOUNT TABLE

-- =========================================================
 
CREATE TABLE Account

(

    AccountNo BIGINT PRIMARY KEY AUTO_INCREMENT,

    CustomerID INT NOT NULL,

    BranchID INT NOT NULL,

    AccountType ENUM('Savings', 'Current') NOT NULL,

    Balance DECIMAL(12,2) DEFAULT 0

        CHECK (Balance >= 0),

    OpenDate DATE DEFAULT (CURRENT_DATE),

    Status ENUM('Active', 'Inactive')

        DEFAULT 'Active',
 
    FOREIGN KEY (CustomerID)

        REFERENCES Customer(CustomerID),
 
    FOREIGN KEY (BranchID)

        REFERENCES Branch(BranchID)

);
 
 
-- =========================================================

-- 6. CREATE TRANSACTIONS TABLE

-- =========================================================
 
CREATE TABLE Transactions    -- bank pass book

(

    TransactionID INT PRIMARY KEY AUTO_INCREMENT,

    AccountNo BIGINT NOT NULL,
 
    TransactionType ENUM('Deposit', 'Withdraw') NOT NULL,
 
    Amount DECIMAL(12,2)

        CHECK (Amount > 0),   -- 1000
 
    TransactionDate DATETIME

        DEFAULT CURRENT_TIMESTAMP,
 
    FOREIGN KEY (AccountNo)

        REFERENCES Account(AccountNo)

);
 
 
 
 
-- =========================================================

-- 8. CREATE AUDIT LOG TABLE

-- =========================================================
 
CREATE TABLE Passbook

(

    AuditID INT PRIMARY KEY AUTO_INCREMENT,
 
    AccountNo BIGINT NOT NULL,
 
    ActionPerformed VARCHAR(50),
 
    OldBalance DECIMAL(12,2),
 
    NewBalance DECIMAL(12,2),
 
    UpdatedOn DATETIME

        DEFAULT CURRENT_TIMESTAMP,
 
    FOREIGN KEY (AccountNo)

        REFERENCES Account(AccountNo)

);
 
 
-- =========================================================

-- PART 1: TRIGGERS

-- =========================================================
 
 DELIMITER //

CREATE TRIGGER prevent_duplicate_account
BEFORE INSERT ON accounts
FOR EACH ROW
BEGIN

    IF EXISTS (
        SELECT 1
        FROM accounts
        WHERE customer_id = NEW.customer_id
          AND branch_id = NEW.branch_id
          AND account_type = NEW.account_type
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Duplicate account entry is not allowed';

    END IF;

END //

DELIMITER ;
-- =========================================================

-- 9. TRIGGER: CHECK NEGATIVE BALANCE

-- =========================================================
 
DELIMITER $$
 
CREATE TRIGGER trg_CheckBalance

BEFORE UPDATE ON Account

FOR EACH ROW

BEGIN
 
    IF NEW.Balance < 0 THEN
 
        SIGNAL SQLSTATE '45000' -- If someone tries to update an account so that its balance becomes negative, 

                                   -- stop the UPDATE and show the error "Balance cannot be negative".

        SET MESSAGE_TEXT =

        'Balance cannot be negative';
 
    END IF;
 
END$$
 
DELIMITER ;
 
 
-- =========================================================

-- 10. TRIGGER: UPDATE ACCOUNT BALANCE

-- =========================================================

-- Deposit  -> Increase Balance

-- Withdraw -> Decrease Balance

-- =========================================================
 
DELIMITER $$
 
CREATE TRIGGER trg_AfterTransaction

AFTER INSERT ON Transactions

FOR EACH ROW

BEGIN
 
    IF NEW.TransactionType = 'Deposit' THEN
 
        UPDATE Account

        SET Balance = Balance + NEW.Amount    -- 1000

        WHERE AccountNo = NEW.AccountNo;
 
    ELSEIF NEW.TransactionType = 'Withdraw' THEN
 
        UPDATE Account

        SET Balance = Balance - NEW.Amount     -- 1000

        WHERE AccountNo = NEW.AccountNo;
 
    END IF;
 
END$$
 
DELIMITER ;
 
 
-- =========================================================

-- 11. TRIGGER: AUDIT BALANCE CHANGES

-- =========================================================
 
DELIMITER $$
 
CREATE TRIGGER trg_AuditBalance

AFTER UPDATE ON Account

FOR EACH ROW

BEGIN
 
    IF OLD.Balance <> NEW.Balance THEN                -- 5000------>2000(salani)------>3000
 
        INSERT INTO AuditLog

        (

            AccountNo,

            ActionPerformed,

            OldBalance,

            NewBalance

        )

        VALUES

        (

            NEW.AccountNo,

            'Balance Updated',

            OLD.Balance,

            NEW.Balance

        );
 
    END IF;
 
END$$
 
DELIMITER ;
 
 
-- =========================================================

-- PART 2: FUNCTIONS

-- =========================================================
 
 
-- =========================================================

-- 12. FUNCTION: GET ACCOUNT STATUS

-- =========================================================
 
DELIMITER $$
 
CREATE FUNCTION GetAccountStatus

(

    pAccountNo BIGINT

)

RETURNS VARCHAR(30)

DETERMINISTIC

BEGIN
 
    DECLARE vBalance DECIMAL(12,2);
 
    SELECT Balance

    INTO vBalance

    FROM Account

    WHERE AccountNo = pAccountNo;
 
    IF vBalance IS NULL THEN
 
        RETURN 'Account Not Found';
 
    ELSEIF vBalance >= 100000 THEN
 
        RETURN 'Premium';
 
    ELSEIF vBalance >= 50000 THEN
 
        RETURN 'Normal';
 
    ELSE
 
        RETURN 'Low Balance';
 
    END IF;
 
END$$
 
DELIMITER ;
 
 
 
-- =========================================================

-- PART 3: STORED PROCEDURES

-- =========================================================
 
 
-- =========================================================

-- 14. PROCEDURE: OPEN NEW ACCOUNT

-- This procedure is used to open a new bank account for an existing customer.

-- =========================================================
 
DELIMITER $$
 
CREATE PROCEDURE OpenAccount

(

    IN pCustomerID INT,

    IN pBranchID INT,

    IN pAccountType VARCHAR(20),

    IN pBalance DECIMAL(12,2)

)

BEGIN
 
    DECLARE vAccountNo BIGINT;  -- We use it to store the newly generated account number.
 
    --  Check Whether Customer Exists in the Customer table.

    IF NOT EXISTS

    (

        SELECT 1   -- We only want to know:Does at least one matching row exist?

        FROM Customer

        WHERE CustomerID = pCustomerID

    ) THEN
 
        SELECT

            'Customer Not Found' AS Message;
 
    -- Check Whether Branch Exists

    ELSEIF NOT EXISTS

    (

        SELECT 1

        FROM Branch

        WHERE BranchID = pBranchID

    ) THEN
 
        SELECT

            'Branch Not Found' AS Message;
 
    -- This checks whether the account type is valid.

    ELSEIF pAccountType NOT IN

    (

        'Savings',

        'Current'

    ) THEN
 
        SELECT

            'Invalid Account Type' AS Message;
 
    -- This prevents the user from opening an account with a negative balance

    ELSEIF pBalance < 0 THEN
 
        SELECT

            'Opening Balance Cannot Be Negative'

            AS Message;
 
    ELSE
 
        INSERT INTO Account

        (

            CustomerID,

            BranchID,

            AccountType,

            Balance,

            OpenDate

        )

        VALUES

        (

            pCustomerID,

            pBranchID,

            pAccountType,

            pBalance,

            CURDATE()

        );
 
        SET vAccountNo = LAST_INSERT_ID();  -- 1,2,3,4
 
        SELECT

            vAccountNo AS AccountNo,

            pBalance AS CurrentBalance,

            'Account Created Successfully'

            AS Message;
 
    END IF;
 
END$$
 
DELIMITER ;
 
 
-- =========================================================

-- 15. PROCEDURE: DEPOSIT MONEY

-- This procedure is used to deposit money into an active bank account.

-- =========================================================
 
DELIMITER $$
 
CREATE PROCEDURE DepositMoney

(

    IN pAccountNo BIGINT,

    IN pAmount DECIMAL(12,2)

)

BEGIN
 
    IF NOT EXISTS  -- Check Whether Account Exists and Is Active

    (

        SELECT 1

        FROM Account

        WHERE AccountNo = pAccountNo

        AND Status = 'Active'

    ) THEN
 
        SELECT

            'Account Not Found or Inactive'

            AS Message;
 
    ELSEIF pAmount <= 0 THEN   -- If the account exists and is active, the procedure checks:
 
        SELECT

            'Deposit Amount Must Be Greater Than Zero'

            AS Message;
 
    ELSE   -- If both checks are successful, the ELSE block executes:
 
        INSERT INTO Transactions

        (

            AccountNo,

            TransactionType,

            Amount

        )

        VALUES

        (

            pAccountNo,

            'Deposit',

            pAmount

        );
 
        SELECT

            pAccountNo AS AccountNo,

            pAmount AS DepositAmount,

            'Deposit Successful' AS Message;
 
    END IF;
 
END$$
 
DELIMITER ;
 
 call openamcount;
-- =========================================================

-- 16. PROCEDURE: WITHDRAW MONEY

-- =========================================================
 
DELIMITER $$
 
CREATE PROCEDURE WithdrawMoney

(

    IN pAccountNo BIGINT,

    IN pAmount DECIMAL(12,2)

)

BEGIN
 
    DECLARE vCurrentBalance DECIMAL(12,2);
 
    SELECT Balance

    INTO vCurrentBalance

    FROM Account

    WHERE AccountNo = pAccountNo

    AND Status = 'Active';
 
    IF vCurrentBalance IS NULL THEN
 
        SELECT

            'Account Not Found or Inactive'

            AS Message;
 
    ELSEIF pAmount <= 0 THEN
 
        SELECT

            'Withdrawal Amount Must Be Greater Than Zero'

            AS Message;
 
    ELSEIF vCurrentBalance < pAmount THEN   -- 50000<10000
 
        SELECT

            'Insufficient Balance'

            AS Message;
 
    ELSE
 
        INSERT INTO Transactions

        (

            AccountNo,

            TransactionType,

            Amount

        )

        VALUES

        (

            pAccountNo,

            'Withdraw',

            pAmount

        );
 
        SELECT

            pAccountNo AS AccountNo,

            pAmount AS WithdrawalAmount,

            'Withdrawal Successful'

            AS Message;
 
    END IF;
 
END$$
 
DELIMITER ;
 
 
-- =========================================================

-- 17. PROCEDURE: TRANSFER MONEY

-- =========================================================
 
DELIMITER $$
 
CREATE PROCEDURE TransferMoney

(

    IN pFromAccount BIGINT,   -- sender  1

    IN pToAccount BIGINT,    -- receiver  1

    IN pAmount DECIMAL(12,2)  -- 50000

)

BEGIN
 
    DECLARE vFromBalance DECIMAL(12,2); -- This creates a local variable to store the current balance of the sender's account
 
    START TRANSACTION; -- A transaction groups multiple operations into one logical unit
 
    -- Check Transfer Amount

    IF pAmount <= 0 THEN
 
        ROLLBACK;  -- The ROLLBACK cancels the current transaction
 
        SELECT

            'Transfer Amount Must Be Greater Than Zero'

            AS Message;
 
    -- Check Whether Both Accounts Are Different

    -- This prevents transferring money from an account to itself.

    ELSEIF pFromAccount = pToAccount THEN   -- 1=1
 
        ROLLBACK;
 
        SELECT

            'Source and Destination Accounts Cannot Be Same'

            AS Message;
 
    -- Check Sender Account

    ELSEIF NOT EXISTS

    (

        SELECT 1

        FROM Account

        WHERE AccountNo = pFromAccount

        AND Status = 'Active'

    ) THEN
 
        ROLLBACK;
 
        SELECT

            'Source Account Not Found or Inactive'

            AS Message;
 
    -- Check Receiver Account

    ELSEIF NOT EXISTS

    (

        SELECT 1

        FROM Account

        WHERE AccountNo = pToAccount  -- 2

        AND Status = 'Active'

    ) THEN
 
        ROLLBACK;
 
        SELECT

            'Destination Account Not Found or Inactive'

            AS Message;
 
    ELSE
 
        -- Get Sender Balance If all previous checks pass:

        SELECT Balance  -- 40000

        INTO vFromBalance  -- 40000

        FROM Account

        WHERE AccountNo =  pFromAccount;
 
        -- Check Sufficient Balance

        IF vFromBalance < pAmount THEN   -- 500000
 
            ROLLBACK;
 
            SELECT

                'Transfer Failed - Insufficient Balance'

                AS Message;
 
        ELSE
 
            -- Withdraw From Sender

            -- If the sender has enough balance:

            INSERT INTO Transactions  -- Your trg_AfterTransaction trigger automatically executes:

            (

                AccountNo,

                TransactionType,

                Amount

            )

            VALUES

            (

                pFromAccount,

                'Withdraw',

                pAmount

            );
 
            -- Deposit To Receiver

            INSERT INTO Transactions

            (

                AccountNo,

                TransactionType,

                Amount

            )

            VALUES

            (

                pToAccount,

                'Deposit',

                pAmount

            );
 
            COMMIT;
 
            SELECT

                pFromAccount AS FromAccount,

                pToAccount AS ToAccount,

                pAmount AS TransferAmount,

                'Transfer Successful'

                AS Message;
 
        END IF;
 
    END IF;
 
END$$
 
DELIMITER ;
 
 
-- =========================================================

-- PART 4: INSERT MASTER DATA

-- =========================================================
 
 
-- =========================================================

-- 19. INSERT BRANCH DATA

-- =========================================================
 
INSERT INTO Branch

(

    BranchName,

    IFSCCode,

    City,

    State,

    ManagerName

)

VALUES

(

    'Connaught Place Branch',

    'HDFC0001001',

    'Delhi',

    'Delhi',

    'Rajesh Sharma'

),

(

    'Sector 18 Branch',

    'HDFC0001002',

    'Noida',

    'Uttar Pradesh',

    'Anita Verma'

),

(

    'Cyber City Branch',

    'HDFC0001003',

    'Gurugram',

    'Haryana',

    'Vikas Mehta'

),

(

    'Vaishali Nagar Branch',

    'HDFC0001004',

    'Jaipur',

    'Rajasthan',

    'Pooja Singh'

),

(

    'Sector 17 Branch',

    'HDFC0001005',

    'Chandigarh',

    'Chandigarh',

    'Amit Kapoor'

);
 
 
-- =========================================================

-- 20. INSERT CUSTOMER DATA

-- =========================================================
 
INSERT INTO Customer

(

    CustomerName,

    Gender,

    DOB,

    Phone,

    Email,

    City,

    State

)

VALUES

(

    'Rahul Sharma',

    'Male',

    '1995-05-14',

    '9876543201',

    'rahul@gmail.com',

    'Delhi',

    'Delhi'

),

(

    'Priya Verma',

    'Female',

    '1997-09-21',

    '9876543202',

    'priya@gmail.com',

    'Noida',

    'Uttar Pradesh'

),

(

    'Amit Kumar',

    'Male',

    '1993-12-05',

    '9876543203',

    'amit@gmail.com',

    'Delhi',

    'Delhi'

),

(

    'Sneha Gupta',

    'Female',

    '1998-01-15',

    '9876543204',

    'sneha@gmail.com',

    'Jaipur',

    'Rajasthan'

),

(

    'Rohit Mehta',

    'Male',

    '1991-08-11',

    '9876543205',

    'rohit@gmail.com',

    'Gurugram',

    'Haryana'

),

(

    'Anjali Singh',

    'Female',

    '1996-06-25',

    '9876543206',

    'anjali@gmail.com',

    'Noida',

    'Uttar Pradesh'

),

(

    'Karan Arora',

    'Male',

    '1992-11-18',

    '9876543207',

    'karan@gmail.com',

    'Delhi',

    'Delhi'

),

(

    'Neha Jain',

    'Female',

    '1999-03-29',

    '9876543208',

    'neha@gmail.com',

    'Jaipur',

    'Rajasthan'

),

(

    'Mohit Yadav',

    'Male',

    '1994-07-12',

    '9876543209',

    'mohit@gmail.com',

    'Chandigarh',

    'Chandigarh'

),

(

    'Pooja Sharma',

    'Female',

    '1995-10-10',

    '9876543210',

    'pooja@gmail.com',

    'Delhi',

    'Delhi'

);
 
 
-- =========================================================

-- 21. INSERT EMPLOYEE DATA

-- =========================================================
 
INSERT INTO Employee

(

    BranchID,

    EmployeeName,

    Designation,

    Salary,

    JoiningDate

)

VALUES

(1, 'Sanjay Kumar', 'Manager', 85000, '2020-01-10'),

(1, 'Ravi Singh', 'Cashier', 35000, '2022-03-15'),

(2, 'Komal Arora', 'Manager', 82000, '2019-06-01'),

(2, 'Ajay Sharma', 'Officer', 45000, '2021-04-12'),

(3, 'Vivek Gupta', 'Manager', 90000, '2018-08-18'),

(3, 'Nitin Jain', 'Cashier', 36000, '2023-01-05'),

(4, 'Renu Sharma', 'Manager', 84000, '2020-11-11'),

(4, 'Deepak Meena', 'Officer', 42000, '2022-09-19'),

(5, 'Arvind Kapoor', 'Manager', 87000, '2019-12-12'),

(5, 'Rakesh Verma', 'Cashier', 34000, '2023-02-22');
 
 
-- =========================================================

-- 22. INSERT ACCOUNT DATA

-- =========================================================
 
INSERT INTO Account

(

    CustomerID,

    BranchID,

    AccountType,

    Balance,

    OpenDate

)

VALUES

(1, 1, 'Savings', 55000, '2023-01-10'),

(2, 2, 'Savings', 78000, '2023-02-15'),

(3, 1, 'Current', 120000, '2023-03-20'),

(4, 4, 'Savings', 45000, '2023-04-12'),

(5, 3, 'Current', 95000, '2023-05-01'),

(6, 2, 'Savings', 25000, '2023-05-20'),

(7, 1, 'Savings', 67000, '2023-06-15'),

(8, 4, 'Current', 150000, '2023-07-02'),

(9, 5, 'Savings', 32000, '2023-08-19'),

(10, 1, 'Savings', 89000, '2023-09-25');
 
 
-- =========================================================

-- 24. INSERT TRANSACTION DATA

-- =========================================================

-- These transactions will automatically update

-- Account.Balance through trg_AfterTransaction.

-- =========================================================
 
INSERT INTO Transactions

(

    AccountNo,

    TransactionType,

    Amount

)

VALUES

(1, 'Deposit', 10000),

(1, 'Withdraw', 5000),

(2, 'Deposit', 15000),

(3, 'Withdraw', 10000),

(4, 'Deposit', 20000),

(5, 'Deposit', 25000),

(6, 'Withdraw', 5000),

(7, 'Deposit', 12000),

(8, 'Withdraw', 30000),

(9, 'Deposit', 7000),

(10, 'Withdraw', 10000),

(2, 'Deposit', 5000),

(3, 'Deposit', 25000),

(4, 'Withdraw', 8000),

(5, 'Withdraw', 12000);
 
 
-- =========================================================

-- PART 5: TEST STORED PROCEDURES

-- =========================================================
 
select * from customer;
 
select * from account;

-- Open new account
 
CALL OpenAccount

(

    10,    -- cid

    2, -- bid

    'savings',

    -100

);
 
 
CALL OpenAccount

(

    2,

    1,

    'xyz',

    200

);
 
select * from account;

-- Deposit money

CALL DepositMoney

(

    2,

0

);
 
select * from transactions;

select * from auditlog;   -- no operation perform
 
-- Withdraw money

CALL WithdrawMoney

(

    1,

    5000

);
 
 
-- Transfer money

CALL TransferMoney

(

    1,   -- sender

    2,   -- receiver

    5000   -- amount

);
 
 
 
-- =========================================================

-- PART 6: TEST FUNCTIONS

-- =========================================================
 
 
-- Get account status

SELECT

    AccountNo,

    Balance,

    GetAccountStatus(AccountNo)

    AS AccountStatus

FROM Account;
 
 
 
-- =========================================================

-- PART 7: VERIFY DATA

-- =========================================================
 
SELECT * FROM Customer;
 
SELECT * FROM Branch;
 
SELECT * FROM Employee;
 
SELECT * FROM Account;
 
SELECT * FROM Transactions;
 
SELECT * FROM Loan;
 
SELECT * FROM AuditLog;
 
 
-- =========================================================

-- CHECK ACCOUNT BALANCES

-- =========================================================
 
SELECT

    AccountNo,

    CustomerID,

    AccountType,

    Balance,

    Status

FROM Account

ORDER BY AccountNo;
 
 
-- =========================================================

-- CHECK TRANSACTION HISTORY WITH CUSTOMER DETAILS

-- =========================================================
 
SELECT

    t.TransactionID,

    t.AccountNo,

    c.CustomerName,

    t.TransactionType,

    t.Amount,

    t.TransactionDate

FROM Transactions t

JOIN Account a

    ON t.AccountNo = a.AccountNo

JOIN Customer c

    ON a.CustomerID = c.CustomerID

ORDER BY t.TransactionDate;
 
 
select * from account;
 
-- 1. Customer Analysis
 
-- Question: Which customers have the highest account balance?
 
SELECT 

    c.CustomerID,

    c.CustomerName,

    a.AccountNo,

    a.AccountType,

    a.Balance

FROM Customer c

JOIN Account a 

    ON c.CustomerID = a.CustomerID

ORDER BY a.Balance DESC;
 
-- Business use: Identifies high-value customers.
 
-- 2. Branch Performance Analysis
 
-- Question: Which branch manages the highest total deposits?
 
SELECT 

    b.BranchName,

    SUM(a.Balance) AS TotalBalance

FROM Branch b

JOIN Account a 

    ON b.BranchID = a.BranchID

GROUP BY b.BranchID, b.BranchName

ORDER BY TotalBalance DESC;
 
-- Business use: Helps management compare branch performance.
 
-- 3. Loan Analysis
 
-- Question: Which loan type has the highest total loan amount?
 
SELECT 

    LoanType,

    COUNT(*) AS NumberOfLoans,

    SUM(LoanAmount) AS TotalLoanAmount

FROM Loan

GROUP BY LoanType

ORDER BY TotalLoanAmount DESC;
 
-- Business use: Helps the bank understand demand for Home, Car, Personal, and Education loans.
 
-- 4. Loan Status Analysis ⭐
 
-- Question: How many loans are Pending, Approved, and Rejected?
 
SELECT 

    LoanStatus,

    COUNT(*) AS LoanCount,

    SUM(LoanAmount) AS TotalLoanAmount

FROM Loan

GROUP BY LoanStatus;
 
-- Business use: Shows the bank's loan approval pipeline.
 
-- For example:
 
-- Approved  →  4 loans

-- Pending   →  2 loans

-- Rejected  →  1 loan

-- 5. Interest Income Analysis ⭐
 
-- You can use your CalculateInterest() function to estimate interest.
 
SELECT

    LoanType,

    SUM(LoanAmount) AS TotalLoanAmount,

    SUM(CalculateInterest(LoanAmount, InterestRate)) 

        AS EstimatedAnnualInterest

FROM Loan

WHERE LoanStatus = 'Approved'

GROUP BY LoanType;
 
-- Business use: Estimates potential interest income from approved loans.
 
-- This is a good place to demonstrate the connection between your function and your business analysis.
 
-- 6. Transaction Analysis ⭐
 
-- Question: How much money is deposited and withdrawn?
 
SELECT

    TransactionType,

    COUNT(*) AS TransactionCount,

    SUM(Amount) AS TotalAmount

FROM Transactions

GROUP BY TransactionType;
 
-- Business use: Helps the bank understand overall money movement.
 
-- 7. Most Active Accounts
 
-- Question: Which accounts perform the most transactions?
 
SELECT

    AccountNo,

    COUNT(*) AS TransactionCount,

    SUM(Amount) AS TotalTransactionAmount

FROM Transactions

GROUP BY AccountNo

ORDER BY TransactionCount DESC;
 
Business use: Identifies highly active customers/accounts.
 
8. Customer + Loan + Account Analysis ⭐
 
This is a very good JOIN analysis for your project.
 
SELECT

    c.CustomerName,

    a.AccountNo,

    a.Balance,

    l.LoanType,

    l.LoanAmount,

    l.LoanStatus

FROM Customer c

JOIN Account a

    ON c.CustomerID = a.CustomerID

LEFT JOIN Loan l

    ON c.CustomerID = l.CustomerID;

-- 8. Customer + Loan + Account Analysis ⭐
 
-- This is a very good JOIN analysis for your project.
 
SELECT

    c.CustomerName,

    a.AccountNo,

    a.Balance,

    l.LoanType,

    l.LoanAmount,

    l.LoanStatus

FROM Customer c

JOIN Account a

    ON c.CustomerID = a.CustomerID

LEFT JOIN Loan l

    ON c.CustomerID = l.CustomerID;    
 