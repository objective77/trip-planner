-- ============================================================
--        TRIP PLANNER SYSTEM - FULL DATABASE SCRIPT
--              SQL Server Management Studio (SSMS)
-- ============================================================

CREATE DATABASE TripPlannerSystem;
GO
USE TripPlannerSystem;
GO

-- ============================================================
--                        TABLES
-- ============================================================

-- ------------------------------------------------------------
-- 1. USERS
-- ------------------------------------------------------------
CREATE TABLE Users (
    UserID              INT             IDENTITY(1,1)   PRIMARY KEY,
    Username            NVARCHAR(100)   NOT NULL        UNIQUE,
    Email               NVARCHAR(200)   NOT NULL        UNIQUE,
    PasswordHash        NVARCHAR(255)   NOT NULL,
    Role                NVARCHAR(20)    NOT NULL        CHECK (Role IN ('Traveler', 'Admin')),
    BudgetLimit         DECIMAL(18,2)   NULL,
    DietaryPreferences  NVARCHAR(255)   NULL,
    IsDeleted           BIT             NOT NULL        DEFAULT 0,
    IsSystemDefined     BIT             NOT NULL        DEFAULT 0,   -- protects root admin
    CreatedAt           DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO

-- ------------------------------------------------------------
-- 2. COMPANIES
-- ------------------------------------------------------------
CREATE TABLE Companies (
    CompanyID       INT             IDENTITY(1,1)   PRIMARY KEY,
    CompanyName     NVARCHAR(150)   NOT NULL        UNIQUE,
    Email           NVARCHAR(200)   NOT NULL        UNIQUE,
    PasswordHash    NVARCHAR(255)   NOT NULL,
    Description     NVARCHAR(1000)  NULL,            -- motto, why choose us, etc.
    IsDeleted       BIT             NOT NULL        DEFAULT 0,
    CreatedAt       DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO

-- ------------------------------------------------------------
-- 3. DEALS
-- ------------------------------------------------------------
CREATE TABLE Deals (
    DealID          INT             IDENTITY(1,1)   PRIMARY KEY,
    CompanyID       INT             NOT NULL        REFERENCES Companies(CompanyID),
    DealName        NVARCHAR(200)   NOT NULL,
    Destination     NVARCHAR(150)   NOT NULL,        -- Pakistani city/location
    Description     NVARCHAR(1000)  NULL,
    BasePrice       DECIMAL(18,2)   NOT NULL,        -- price for 1 person, economy tier
    MaxCapacity     INT             NOT NULL,
    SeatsBooked     INT             NOT NULL        DEFAULT 0,
    IsActive        BIT             NOT NULL        DEFAULT 1,
    IsDeleted       BIT             NOT NULL        DEFAULT 0,
    -- Limited-time deal fields (NULL = regular deal, always active until manual deactivation)
    StartDate       DATE            NULL,
    EndDate         DATE            NULL,
    CreatedAt       DATETIME        NOT NULL        DEFAULT GETDATE(),
    CONSTRAINT chk_Capacity CHECK (MaxCapacity >= 1),
    CONSTRAINT chk_Seats    CHECK (SeatsBooked >= 0),
    CONSTRAINT chk_Dates    CHECK (EndDate IS NULL OR EndDate >= StartDate)
);
GO

-- ------------------------------------------------------------
-- 4. DEAL TIERS
-- ------------------------------------------------------------
CREATE TABLE DealTiers (
    TierID          INT             IDENTITY(1,1)   PRIMARY KEY,
    DealID          INT             NOT NULL        REFERENCES Deals(DealID),
    TierName        NVARCHAR(50)    NOT NULL        CHECK (TierName IN ('Economy', 'Deluxe', 'Luxury')),
    PriceMultiplier DECIMAL(18,2)   NOT NULL        DEFAULT 1.00,   -- company can edit
    IsActive        BIT             NOT NULL        DEFAULT 1,       -- hide without deleting
    CONSTRAINT uq_DealTier UNIQUE (DealID, TierName)
);
GO

-- ------------------------------------------------------------
-- 5. COMPANY DISCOUNTS  (one row per company, their discount profile)
-- ------------------------------------------------------------
CREATE TABLE CompanyDiscounts (
    DiscountID          INT             IDENTITY(1,1)   PRIMARY KEY,
    CompanyID           INT             NOT NULL        REFERENCES Companies(CompanyID) UNIQUE,
    GroupThreshold      INT             NOT NULL        DEFAULT 10,   -- min people for bulk
    GroupDiscountRate   DECIMAL(18,2)   NOT NULL        DEFAULT 0.15, -- 15%
    FamilyDiscountRate  DECIMAL(18,2)   NOT NULL        DEFAULT 0.10, -- 10%
    FriendsDiscountRate DECIMAL(18,2)   NOT NULL        DEFAULT 0.05, -- 5%
    CONSTRAINT chk_GroupRate    CHECK (GroupDiscountRate   BETWEEN 0 AND 1),
    CONSTRAINT chk_FamilyRate   CHECK (FamilyDiscountRate  BETWEEN 0 AND 1),
    CONSTRAINT chk_FriendsRate  CHECK (FriendsDiscountRate BETWEEN 0 AND 1)
);
GO

-- ------------------------------------------------------------
-- 6. DISCOUNT RULES  (generic, flexible per-rule table)
-- ------------------------------------------------------------
CREATE TABLE DiscountRules (
    RuleID              INT             IDENTITY(1,1)   PRIMARY KEY,
    CompanyID           INT             NOT NULL        REFERENCES Companies(CompanyID),
    RuleType            NVARCHAR(20)    NOT NULL        CHECK (RuleType IN ('GroupSize', 'Relationship')),
    ThresholdValue      NVARCHAR(50)    NOT NULL,       -- e.g. '10' for group, 'Family' for relationship
    DiscountPercentage  DECIMAL(18,2)   NOT NULL,
    CONSTRAINT chk_RuleDiscount CHECK (DiscountPercentage BETWEEN 0 AND 1)
);
GO

-- ------------------------------------------------------------
-- 7. BOOKINGS  (also serves as full booking history)
-- ------------------------------------------------------------
CREATE TABLE Bookings (
    BookingID           INT             IDENTITY(1,1)   PRIMARY KEY,
    UserID              INT             NOT NULL        REFERENCES Users(UserID),
    DealID              INT             NOT NULL        REFERENCES Deals(DealID),
    TierID              INT             NOT NULL        REFERENCES DealTiers(TierID),
    NumberOfPeople      INT             NOT NULL,
    RelationshipType    NVARCHAR(20)    NOT NULL        CHECK (RelationshipType IN ('Solo', 'Family', 'Friends')),
    FinalPrice          DECIMAL(18,2)   NOT NULL,       -- calculated by C# pricing engine
    BookingDate         DATETIME        NOT NULL        DEFAULT GETDATE(),
    Status              NVARCHAR(20)    NOT NULL        DEFAULT 'Confirmed'
                                                        CHECK (Status IN ('Confirmed', 'Flagged', 'Cancelled')),
    IsDeleted           BIT             NOT NULL        DEFAULT 0,
    CONSTRAINT chk_NumPeople CHECK (NumberOfPeople BETWEEN 1 AND 50)
);
GO

-- ------------------------------------------------------------
-- 8. PAST DEALS  (snapshot of deal details at time of booking for traveler history)
-- ------------------------------------------------------------
CREATE TABLE PastDeals (
    PastDealID          INT             IDENTITY(1,1)   PRIMARY KEY,
    UserID              INT             NOT NULL        REFERENCES Users(UserID),
    DealID              INT             NOT NULL        REFERENCES Deals(DealID),
    BookingID           INT             NOT NULL        REFERENCES Bookings(BookingID),
    SnapshotDealName    NVARCHAR(200)   NOT NULL,
    SnapshotDestination NVARCHAR(150)   NOT NULL,
    SnapshotBasePrice   DECIMAL(18,2)   NOT NULL,
    SnapshotTierName    NVARCHAR(50)    NOT NULL,       -- tier chosen at time of booking
    SnapshotDate        DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO

-- ------------------------------------------------------------
-- 9. PRICE HISTORY  (snapshot of base price + all tier multipliers at time of change)
-- ------------------------------------------------------------
CREATE TABLE PriceHistory (
    HistoryID               INT             IDENTITY(1,1)   PRIMARY KEY,
    DealID                  INT             NOT NULL        REFERENCES Deals(DealID),
    -- Base price snapshot
    OldBasePrice            DECIMAL(18,2)   NOT NULL,
    NewBasePrice            DECIMAL(18,2)   NOT NULL,
    -- Tier multiplier snapshot at time of change (full picture)
    EconomyMultiplier       DECIMAL(18,2)   NULL,
    DeluxeMultiplier        DECIMAL(18,2)   NULL,
    LuxuryMultiplier        DECIMAL(18,2)   NULL,
    ChangedBy               NVARCHAR(150)   NOT NULL,       -- username or 'SYSTEM'
    ChangedAt               DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO

-- ------------------------------------------------------------
-- 10. LOYALTY MEMBERS  (company tracks its loyal users)
-- ------------------------------------------------------------
CREATE TABLE LoyaltyMembers (
    LoyaltyID   INT         IDENTITY(1,1)   PRIMARY KEY,
    CompanyID   INT         NOT NULL        REFERENCES Companies(CompanyID),
    UserID      INT         NOT NULL        REFERENCES Users(UserID),
    AwardedAt   DATETIME    NOT NULL        DEFAULT GETDATE(),
    CONSTRAINT uq_LoyaltyMember UNIQUE (CompanyID, UserID)
);
GO

-- ------------------------------------------------------------
-- 11. REVIEWS
-- ------------------------------------------------------------
CREATE TABLE Reviews (
    ReviewID    INT             IDENTITY(1,1)   PRIMARY KEY,
    UserID      INT             NOT NULL        REFERENCES Users(UserID),
    DealID      INT             NOT NULL        REFERENCES Deals(DealID),
    BookingID   INT             NOT NULL        REFERENCES Bookings(BookingID),
    Rating      INT             NOT NULL        CHECK (Rating BETWEEN 1 AND 5),
    Comment     NVARCHAR(1000)  NULL,
    ReviewDate  DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO

-- ------------------------------------------------------------
-- 12. AUDIT LOGS
-- ------------------------------------------------------------
CREATE TABLE AuditLogs (
    LogID           INT             IDENTITY(1,1)   PRIMARY KEY,
    EventType       NVARCHAR(50)    NOT NULL        CHECK (EventType IN ('Login', 'Error', 'PriceChange', 'SystemEvent', 'DealExpired', 'LoyaltyAwarded')),
    Description     NVARCHAR(1000)  NOT NULL,
    PerformedBy     NVARCHAR(150)   NOT NULL,       -- username or 'SYSTEM'
    LoggedAt        DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO


-- ============================================================
--                   NON-CLUSTERED INDEXES
-- ============================================================

CREATE NONCLUSTERED INDEX idx_Deals_CompanyID      ON Deals(CompanyID);
CREATE NONCLUSTERED INDEX idx_DealTiers_DealID     ON DealTiers(DealID);
CREATE NONCLUSTERED INDEX idx_Bookings_UserID      ON Bookings(UserID);
CREATE NONCLUSTERED INDEX idx_Bookings_DealID      ON Bookings(DealID);
CREATE NONCLUSTERED INDEX idx_PriceHistory_DealID  ON PriceHistory(DealID);
CREATE NONCLUSTERED INDEX idx_PastDeals_UserID     ON PastDeals(UserID);
CREATE NONCLUSTERED INDEX idx_LoyaltyMembers_CompanyID ON LoyaltyMembers(CompanyID);
GO


-- ============================================================
--                        TRIGGERS
-- ============================================================

-- ------------------------------------------------------------
-- T1: AFTER UPDATE on Deals (BasePrice)
--     Logs old/new base price + current tier multiplier snapshot into PriceHistory
-- ------------------------------------------------------------
CREATE TRIGGER trg_PriceHistory
ON Deals
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Only fire if BasePrice actually changed
    IF NOT UPDATE(BasePrice) RETURN;

    INSERT INTO PriceHistory (
        DealID,
        OldBasePrice,
        NewBasePrice,
        EconomyMultiplier,
        DeluxeMultiplier,
        LuxuryMultiplier,
        ChangedBy,
        ChangedAt
    )
    SELECT
        i.DealID,
        d.BasePrice,        -- old value (from deleted pseudo-table)
        i.BasePrice,        -- new value (from inserted pseudo-table)
        -- Snapshot current multipliers for this deal
        (SELECT PriceMultiplier FROM DealTiers WHERE DealID = i.DealID AND TierName = 'Economy' AND IsActive = 1),
        (SELECT PriceMultiplier FROM DealTiers WHERE DealID = i.DealID AND TierName = 'Deluxe'  AND IsActive = 1),
        (SELECT PriceMultiplier FROM DealTiers WHERE DealID = i.DealID AND TierName = 'Luxury'  AND IsActive = 1),
        SYSTEM_USER,
        GETDATE()
    FROM inserted i
    INNER JOIN deleted d ON i.DealID = d.DealID
    WHERE i.BasePrice <> d.BasePrice;

    -- Also log to AuditLogs
    INSERT INTO AuditLogs (EventType, Description, PerformedBy)
    SELECT
        'PriceChange',
        'BasePrice updated for DealID ' + CAST(i.DealID AS NVARCHAR) +
        ': ' + CAST(d.BasePrice AS NVARCHAR) + ' -> ' + CAST(i.BasePrice AS NVARCHAR),
        SYSTEM_USER
    FROM inserted i
    INNER JOIN deleted d ON i.DealID = d.DealID
    WHERE i.BasePrice <> d.BasePrice;
END;
GO

-- ------------------------------------------------------------
-- T2: AFTER INSERT on Bookings - Capacity Safety Guard
--     Rolls back booking if deal is already at max capacity
-- ------------------------------------------------------------
CREATE TRIGGER trg_CapacityGuard
ON Bookings
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN Deals d ON i.DealID = d.DealID
        WHERE (d.SeatsBooked + i.NumberOfPeople) > d.MaxCapacity
    )
    BEGIN
        RAISERROR('Booking failed: Deal has reached maximum capacity.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- If capacity OK, increment SeatsBooked
    UPDATE d
    SET d.SeatsBooked = d.SeatsBooked + i.NumberOfPeople
    FROM Deals d
    INNER JOIN inserted i ON d.DealID = i.DealID;
END;
GO

-- ------------------------------------------------------------
-- T3: AFTER INSERT on Bookings - PastDeals Snapshot
--     Automatically saves a deal snapshot for the user's history
-- ------------------------------------------------------------
CREATE TRIGGER trg_PastDealSnapshot
ON Bookings
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO PastDeals (
        UserID,
        DealID,
        BookingID,
        SnapshotDealName,
        SnapshotDestination,
        SnapshotBasePrice,
        SnapshotTierName,
        SnapshotDate
    )
    SELECT
        i.UserID,
        i.DealID,
        i.BookingID,
        d.DealName,
        d.Destination,
        d.BasePrice,
        t.TierName,
        GETDATE()
    FROM inserted i
    INNER JOIN Deals     d ON i.DealID = d.DealID
    INNER JOIN DealTiers t ON i.TierID = t.TierID;
END;
GO

-- ------------------------------------------------------------
-- T4: AFTER INSERT on Bookings - Loyalty Check
--     If a user has made more than 5 confirmed bookings with one company,
--     they are added to that company's LoyaltyMembers (if not already there)
-- ------------------------------------------------------------
CREATE TRIGGER trg_LoyaltyCheck
ON Bookings
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO LoyaltyMembers (CompanyID, UserID)
    SELECT d.CompanyID, i.UserID
    FROM inserted i
    INNER JOIN Deals d ON i.DealID = d.DealID
    WHERE i.Status = 'Confirmed'
      AND NOT EXISTS (
            SELECT 1 FROM LoyaltyMembers lm
            WHERE lm.CompanyID = d.CompanyID AND lm.UserID = i.UserID
      )
      AND (
            SELECT COUNT(*)
            FROM Bookings b
            INNER JOIN Deals d2 ON b.DealID = d2.DealID
            WHERE b.UserID = i.UserID
              AND d2.CompanyID = d.CompanyID
              AND b.Status = 'Confirmed'
      ) > 5;

    -- Log loyalty awards
    INSERT INTO AuditLogs (EventType, Description, PerformedBy)
    SELECT
        'LoyaltyAwarded',
        'UserID ' + CAST(i.UserID AS NVARCHAR) + ' awarded loyalty status with CompanyID ' + CAST(d.CompanyID AS NVARCHAR),
        'SYSTEM'
    FROM inserted i
    INNER JOIN Deals d ON i.DealID = d.DealID
    WHERE EXISTS (
        SELECT 1 FROM LoyaltyMembers lm
        WHERE lm.CompanyID = d.CompanyID AND lm.UserID = i.UserID
    );
END;
GO


-- ============================================================
--            AUTO-EXPIRY: SQL SERVER AGENT JOB
-- ============================================================
-- This job runs every day at midnight.
-- It sets IsActive = 0 for any limited-time deal whose EndDate has passed.
-- It is the simplest and most reliable approach for a student project —
-- no complex trigger date logic, just a scheduled cleanup job.
--
-- HOW TO SET UP IN SSMS:
--   SQL Server Agent → Jobs → New Job
--   Name: "DealAutoExpiry"
--   Step: Run the SQL below
--   Schedule: Daily at 00:00
--
-- The stored procedure below can also be called manually for testing.
-- ============================================================

CREATE PROCEDURE sp_AutoExpireDeals
AS
BEGIN
    SET NOCOUNT ON;

    -- Expire deals where EndDate has passed and they are still active
    UPDATE Deals
    SET IsActive = 0
    WHERE EndDate IS NOT NULL
      AND EndDate < CAST(GETDATE() AS DATE)
      AND IsActive = 1
      AND IsDeleted = 0;

    -- Log each expiry
    INSERT INTO AuditLogs (EventType, Description, PerformedBy)
    SELECT
        'DealExpired',
        'DealID ' + CAST(DealID AS NVARCHAR) + ' (' + DealName + ') auto-expired on ' + CAST(GETDATE() AS NVARCHAR),
        'SYSTEM'
    FROM Deals
    WHERE EndDate IS NOT NULL
      AND EndDate < CAST(GETDATE() AS DATE)
      AND IsActive = 0
      AND IsDeleted = 0;
END;
GO


-- ============================================================
--                    STORED PROCEDURES
-- ============================================================

-- ------------------------------------------------------------
-- SP1: Book a Trip (atomic transaction)
--      Handles insert into Bookings + seat increment atomically
--      Seat increment is handled by trg_CapacityGuard trigger
-- ------------------------------------------------------------
CREATE PROCEDURE sp_BookTrip
    @UserID             INT,
    @DealID             INT,
    @TierID             INT,
    @NumberOfPeople     INT,
    @RelationshipType   NVARCHAR(20),
    @FinalPrice         DECIMAL(18,2)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO Bookings (UserID, DealID, TierID, NumberOfPeople, RelationshipType, FinalPrice, Status)
        VALUES (@UserID, @DealID, @TierID, @NumberOfPeople, @RelationshipType, @FinalPrice, 'Confirmed');

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        -- Re-raise the error so C# catch block can show user-friendly message
        THROW;
    END CATCH
END;
GO

-- ------------------------------------------------------------
-- SP2: Utilization Report
--      Compares MaxCapacity vs SeatsBooked per deal (KPI)
-- ------------------------------------------------------------
CREATE PROCEDURE sp_UtilizationReport
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        d.DealID,
        d.DealName,
        d.Destination,
        c.CompanyName,
        d.MaxCapacity,
        d.SeatsBooked,
        (d.MaxCapacity - d.SeatsBooked)                                         AS SeatsRemaining,
        CAST(d.SeatsBooked AS DECIMAL(18,2)) / CAST(d.MaxCapacity AS DECIMAL(18,2)) * 100  AS UtilizationPct
    FROM Deals d
    INNER JOIN Companies c ON d.CompanyID = c.CompanyID
    WHERE d.IsDeleted = 0
    ORDER BY UtilizationPct DESC;
END;
GO

-- ------------------------------------------------------------
-- SP3: Update Company Discount Profile (UPSERT)
--      If company has no discount row yet, inserts one; otherwise updates
-- ------------------------------------------------------------
CREATE PROCEDURE sp_UpdateCompanyDiscounts
    @CompanyID          INT,
    @GroupThreshold     INT,
    @GroupRate          DECIMAL(18,2),
    @FamilyRate         DECIMAL(18,2),
    @FriendsRate        DECIMAL(18,2)
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM CompanyDiscounts WHERE CompanyID = @CompanyID)
        UPDATE CompanyDiscounts
        SET GroupThreshold      = @GroupThreshold,
            GroupDiscountRate   = @GroupRate,
            FamilyDiscountRate  = @FamilyRate,
            FriendsDiscountRate = @FriendsRate
        WHERE CompanyID = @CompanyID;
    ELSE
        INSERT INTO CompanyDiscounts (CompanyID, GroupThreshold, GroupDiscountRate, FamilyDiscountRate, FriendsDiscountRate)
        VALUES (@CompanyID, @GroupThreshold, @GroupRate, @FamilyRate, @FriendsRate);
END;
GO


-- ============================================================
--                          VIEWS
-- ============================================================

-- ------------------------------------------------------------
-- V1: Trending Destinations - most booked cities
-- ------------------------------------------------------------
CREATE VIEW vw_TrendingDestinations AS
    SELECT
        d.Destination,
        COUNT(b.BookingID) AS TotalBookings
    FROM Bookings b
    INNER JOIN Deals d ON b.DealID = d.DealID
    WHERE b.Status = 'Confirmed'
      AND b.IsDeleted = 0
    GROUP BY d.Destination;
GO

-- ------------------------------------------------------------
-- V2: Gross Revenue - SUM of all confirmed booking final prices
-- ------------------------------------------------------------
CREATE VIEW vw_GrossRevenue AS
    SELECT
        SUM(FinalPrice) AS TotalRevenue,
        COUNT(BookingID) AS TotalBookings
    FROM Bookings
    WHERE Status = 'Confirmed'
      AND IsDeleted = 0;
GO

-- ------------------------------------------------------------
-- V3: Top Vendor - company ranked by confirmed booking count
-- ------------------------------------------------------------
CREATE VIEW vw_TopVendor AS
    SELECT
        c.CompanyID,
        c.CompanyName,
        COUNT(b.BookingID)  AS TotalBookings,
        SUM(b.FinalPrice)   AS TotalRevenue
    FROM Bookings b
    INNER JOIN Deals    d ON b.DealID     = d.DealID
    INNER JOIN Companies c ON d.CompanyID = c.CompanyID
    WHERE b.Status    = 'Confirmed'
      AND b.IsDeleted = 0
      AND c.IsDeleted = 0
    GROUP BY c.CompanyID, c.CompanyName;
GO

-- ------------------------------------------------------------
-- V4: Deal Comparison - MIN/MAX base price per destination
-- ------------------------------------------------------------
CREATE VIEW vw_DealComparison AS
    SELECT
        Destination,
        MIN(BasePrice) AS CheapestDeal,
        MAX(BasePrice) AS MostExpensiveDeal,
        COUNT(DealID)  AS TotalDealsAvailable
    FROM Deals
    WHERE IsActive  = 1
      AND IsDeleted = 0
    GROUP BY Destination;
GO

-- ------------------------------------------------------------
-- V5: Global Stats Dashboard - INNER JOIN across 4+ tables
-- ------------------------------------------------------------
CREATE VIEW vw_GlobalStats AS
    SELECT
        u.UserID,
        u.Username,
        u.Email,
        b.BookingID,
        b.BookingDate,
        b.FinalPrice,
        b.Status        AS BookingStatus,
        d.DealName,
        d.Destination,
        d.BasePrice,
        t.TierName,
        c.CompanyName
    FROM Bookings   b
    INNER JOIN Users        u ON b.UserID   = u.UserID
    INNER JOIN Deals        d ON b.DealID   = d.DealID
    INNER JOIN DealTiers    t ON b.TierID   = t.TierID
    INNER JOIN Companies    c ON d.CompanyID = c.CompanyID
    WHERE b.IsDeleted = 0
      AND u.IsDeleted = 0
      AND d.IsDeleted = 0
      AND c.IsDeleted = 0;
GO

-- ------------------------------------------------------------
-- V6: Dispute Portal - flagged bookings and soft-deleted records for admin
-- ------------------------------------------------------------
CREATE VIEW vw_DisputePortal AS
    SELECT
        b.BookingID,
        u.Username,
        u.Email,
        d.DealName,
        d.Destination,
        c.CompanyName,
        b.FinalPrice,
        b.BookingDate,
        b.Status,
        b.IsDeleted     AS BookingDeleted
    FROM Bookings   b
    INNER JOIN Users        u ON b.UserID    = u.UserID
    INNER JOIN Deals        d ON b.DealID    = d.DealID
    INNER JOIN Companies    c ON d.CompanyID = c.CompanyID
    WHERE b.Status = 'Flagged'
       OR b.IsDeleted = 1;
GO


-- ============================================================
--                      SEED DATA
--          (sample rows to test and demonstrate)
-- ============================================================

-- Root Admin (IsSystemDefined = 1 protects from deletion)
INSERT INTO Users (Username, Email, PasswordHash, Role, IsSystemDefined)
VALUES ('root_admin', 'admin@tripplanner.pk', 'HASHED_PASSWORD_HERE', 'Admin', 1);

-- Sample Traveler
INSERT INTO Users (Username, Email, PasswordHash, Role, BudgetLimit, DietaryPreferences)
VALUES ('ali_traveler', 'ali@email.com', 'HASHED_PASSWORD_HERE', 'Traveler', 50000.00, 'Vegetarian');

-- Sample Company
INSERT INTO Companies (CompanyName, Email, PasswordHash, Description)
VALUES (
    'Roam Pakistan Tours',
    'contact@roampakistan.pk',
    'HASHED_PASSWORD_HERE',
    'Your trusted partner for discovering the beauty of Pakistan. From the mountains of Gilgit to the shores of Gwadar, we offer premium travel experiences at every budget.'
);

-- Company Discount Profile
INSERT INTO CompanyDiscounts (CompanyID, GroupThreshold, GroupDiscountRate, FamilyDiscountRate, FriendsDiscountRate)
VALUES (1, 10, 0.15, 0.10, 0.05);

-- Sample Regular Deal (no expiry)
INSERT INTO Deals (CompanyID, DealName, Destination, Description, BasePrice, MaxCapacity)
VALUES (
    1,
    'Hunza Valley Explorer',
    'Hunza',
    'A breathtaking 5-day tour through the valleys of Hunza. Includes transport, hotel, and guided trek.',
    15000.00,
    30
);

-- Sample Limited-Time Deal (flash sale)
INSERT INTO Deals (CompanyID, DealName, Destination, Description, BasePrice, MaxCapacity, StartDate, EndDate)
VALUES (
    1,
    'Lahore Heritage Flash Sale',
    'Lahore',
    'Limited weekend deal covering Badshahi Mosque, Lahore Fort, and Food Street tour.',
    8000.00,
    20,
    '2025-06-01',
    '2025-06-07'
);

-- Tiers for Deal 1 (Hunza)
INSERT INTO DealTiers (DealID, TierName, PriceMultiplier) VALUES (1, 'Economy', 1.00);
INSERT INTO DealTiers (DealID, TierName, PriceMultiplier) VALUES (1, 'Deluxe',  1.30);
INSERT INTO DealTiers (DealID, TierName, PriceMultiplier) VALUES (1, 'Luxury',  1.80);

-- Tiers for Deal 2 (Lahore flash sale)
INSERT INTO DealTiers (DealID, TierName, PriceMultiplier) VALUES (2, 'Economy', 1.00);
INSERT INTO DealTiers (DealID, TierName, PriceMultiplier) VALUES (2, 'Deluxe',  1.25);
INSERT INTO DealTiers (DealID, TierName, PriceMultiplier) VALUES (2, 'Luxury',  1.70);

GO

-- ============================================================
--                     QUICK TEST QUERIES
-- ============================================================

-- Check all active deals
-- SELECT * FROM Deals WHERE IsActive = 1 AND IsDeleted = 0;

-- Check trending destinations
-- SELECT * FROM vw_TrendingDestinations ORDER BY TotalBookings DESC;

-- Check deal comparison (price spread by city)
-- SELECT * FROM vw_DealComparison;

-- Run utilization report
-- EXEC sp_UtilizationReport;

-- Manually expire deals (for testing without Agent Job)
-- EXEC sp_AutoExpireDeals;

-- ============================================================
--                        END OF SCRIPT
-- ============================================================
