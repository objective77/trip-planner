-- ============================================================
--        TRIP PLANNER SYSTEM - COMPLETE DATABASE SCRIPT
--              SQL Server Management Studio (SSMS)
--         Includes all updates and changes up to date
-- ============================================================

-- Drop and recreate database
IF EXISTS (SELECT name FROM sys.databases WHERE name = 'TripPlannerSystem')
BEGIN
    ALTER DATABASE TripPlannerSystem SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE TripPlannerSystem;
END
GO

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
    DietaryPreferences  NVARCHAR(255)   NULL,
    IsDeleted           BIT             NOT NULL        DEFAULT 0,
    IsSystemDefined     BIT             NOT NULL        DEFAULT 0,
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
    Description     NVARCHAR(1000)  NULL,
    LogoPath        NVARCHAR(500)   NULL,
    IsDeleted       BIT             NOT NULL        DEFAULT 0,
    CreatedAt       DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO

-- ------------------------------------------------------------
-- 3. DEALS
-- ------------------------------------------------------------
CREATE TABLE Deals (
    DealID              INT             IDENTITY(1,1)   PRIMARY KEY,
    CompanyID           INT             NOT NULL        REFERENCES Companies(CompanyID),
    DealName            NVARCHAR(200)   NOT NULL,
    Destination         NVARCHAR(150)   NOT NULL,
    Description         NVARCHAR(1000)  NULL,
    BasePrice           DECIMAL(18,2)   NOT NULL,
    MaxCapacity         INT             NOT NULL,
    SeatsBooked         INT             NOT NULL        DEFAULT 0,
    TripDurationDays    INT             NOT NULL        DEFAULT 1,
    IsActive            BIT             NOT NULL        DEFAULT 1,
    IsDeleted           BIT             NOT NULL        DEFAULT 0,
    StartDate           DATE            NULL,
    EndDate             DATE            NULL,
    CreatedAt           DATETIME        NOT NULL        DEFAULT GETDATE(),
    CONSTRAINT chk_Capacity         CHECK (MaxCapacity >= 1),
    CONSTRAINT chk_Seats            CHECK (SeatsBooked >= 0),
    CONSTRAINT chk_Dates            CHECK (EndDate IS NULL OR EndDate >= StartDate),
    CONSTRAINT chk_TripDuration     CHECK (TripDurationDays >= 1),
    CONSTRAINT chk_StartDateNotPast CHECK (StartDate IS NULL OR StartDate >= CAST(GETDATE() AS DATE))
);
GO

-- ------------------------------------------------------------
-- 4. DEAL TIERS
-- ------------------------------------------------------------
CREATE TABLE DealTiers (
    TierID          INT             IDENTITY(1,1)   PRIMARY KEY,
    DealID          INT             NOT NULL        REFERENCES Deals(DealID),
    TierName        NVARCHAR(50)    NOT NULL        CHECK (TierName IN ('Economy', 'Deluxe', 'Luxury')),
    PriceMultiplier DECIMAL(18,2)   NOT NULL        DEFAULT 1.00,
    IsActive        BIT             NOT NULL        DEFAULT 1,
    CONSTRAINT uq_DealTier UNIQUE (DealID, TierName)
);
GO

-- ------------------------------------------------------------
-- 5. COMPANY DISCOUNTS
-- ------------------------------------------------------------
CREATE TABLE CompanyDiscounts (
    DiscountID          INT             IDENTITY(1,1)   PRIMARY KEY,
    CompanyID           INT             NOT NULL        REFERENCES Companies(CompanyID) UNIQUE,
    GroupThreshold      INT             NOT NULL        DEFAULT 10,
    GroupDiscountRate   DECIMAL(18,2)   NOT NULL        DEFAULT 0.15,
    FamilyDiscountRate  DECIMAL(18,2)   NOT NULL        DEFAULT 0.10,
    FriendsDiscountRate DECIMAL(18,2)   NOT NULL        DEFAULT 0.05,
    CONSTRAINT chk_GroupRate    CHECK (GroupDiscountRate   BETWEEN 0 AND 1),
    CONSTRAINT chk_FamilyRate   CHECK (FamilyDiscountRate  BETWEEN 0 AND 1),
    CONSTRAINT chk_FriendsRate  CHECK (FriendsDiscountRate BETWEEN 0 AND 1)
);
GO

-- ------------------------------------------------------------
-- 6. BOOKINGS
-- ------------------------------------------------------------
CREATE TABLE Bookings (
    BookingID           INT             IDENTITY(1,1)   PRIMARY KEY,
    UserID              INT             NOT NULL        REFERENCES Users(UserID),
    DealID              INT             NOT NULL        REFERENCES Deals(DealID),
    TierID              INT             NOT NULL        REFERENCES DealTiers(TierID),
    NumberOfPeople      INT             NOT NULL,
    RelationshipType    NVARCHAR(20)    NOT NULL        CHECK (RelationshipType IN ('Solo', 'Family', 'Friends')),
    FinalPrice          DECIMAL(18,2)   NOT NULL,
    BookingDate         DATETIME        NOT NULL        DEFAULT GETDATE(),
    BookingStartDate    DATE            NOT NULL        DEFAULT GETDATE(),
    BookingEndDate      DATE            NOT NULL        DEFAULT GETDATE(),
    Status              NVARCHAR(20)    NOT NULL        DEFAULT 'Confirmed'
                                                        CHECK (Status IN ('Pending', 'Confirmed', 'Flagged', 'Cancelled')),
    IsDeleted           BIT             NOT NULL        DEFAULT 0,
    CONSTRAINT chk_NumPeople    CHECK (NumberOfPeople BETWEEN 1 AND 50),
    CONSTRAINT chk_BookingDates CHECK (BookingEndDate >= BookingStartDate)
);
GO

-- ------------------------------------------------------------
-- 7. PAST DEALS
-- ------------------------------------------------------------
CREATE TABLE PastDeals (
    PastDealID          INT             IDENTITY(1,1)   PRIMARY KEY,
    UserID              INT             NOT NULL        REFERENCES Users(UserID),
    DealID              INT             NOT NULL        REFERENCES Deals(DealID),
    BookingID           INT             NOT NULL        REFERENCES Bookings(BookingID),
    SnapshotDealName    NVARCHAR(200)   NOT NULL,
    SnapshotDestination NVARCHAR(150)   NOT NULL,
    SnapshotBasePrice   DECIMAL(18,2)   NOT NULL,
    SnapshotTierName    NVARCHAR(50)    NOT NULL,
    BookingStartDate    DATE            NOT NULL        DEFAULT GETDATE(),
    BookingEndDate      DATE            NOT NULL        DEFAULT GETDATE(),
    SnapshotDate        DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO

-- ------------------------------------------------------------
-- 8. PRICE HISTORY
-- ------------------------------------------------------------
CREATE TABLE PriceHistory (
    HistoryID               INT             IDENTITY(1,1)   PRIMARY KEY,
    DealID                  INT             NOT NULL        REFERENCES Deals(DealID),
    OldBasePrice            DECIMAL(18,2)   NOT NULL,
    NewBasePrice            DECIMAL(18,2)   NOT NULL,
    EconomyMultiplier       DECIMAL(18,2)   NULL,
    DeluxeMultiplier        DECIMAL(18,2)   NULL,
    LuxuryMultiplier        DECIMAL(18,2)   NULL,
    ChangedBy               NVARCHAR(150)   NOT NULL,
    ChangedAt               DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO

-- ------------------------------------------------------------
-- 9. LOYALTY MEMBERS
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
-- 10. REVIEWS
-- ------------------------------------------------------------
CREATE TABLE Reviews (
    ReviewID    INT             IDENTITY(1,1)   PRIMARY KEY,
    UserID      INT             NOT NULL        REFERENCES Users(UserID),
    DealID      INT             NOT NULL        REFERENCES Deals(DealID),
    BookingID   INT             NOT NULL        REFERENCES Bookings(BookingID),
    Rating      INT             NOT NULL        CHECK (Rating BETWEEN 1 AND 5),
    Comment     NVARCHAR(1000)  NULL,
    ReviewDate  DATETIME        NOT NULL        DEFAULT GETDATE(),
    CONSTRAINT uq_UserDealReview UNIQUE (UserID, DealID)
);
GO

-- ------------------------------------------------------------
-- 11. AUDIT LOGS
-- ------------------------------------------------------------
CREATE TABLE AuditLogs (
    LogID           INT             IDENTITY(1,1)   PRIMARY KEY,
    EventType       NVARCHAR(50)    NOT NULL        CHECK (EventType IN (
                                                        'Login', 'Logout', 'Error',
                                                        'PriceChange', 'SystemEvent',
                                                        'DealExpired', 'LoyaltyAwarded',
                                                        'BookingConfirmed', 'BookingCancelled',
                                                        'DiscountApplied'
                                                    )),
    Description     NVARCHAR(1000)  NOT NULL,
    PerformedBy     NVARCHAR(150)   NOT NULL,
    LoggedAt        DATETIME        NOT NULL        DEFAULT GETDATE()
);
GO

-- ============================================================
--                   NON-CLUSTERED INDEXES
-- ============================================================
CREATE NONCLUSTERED INDEX idx_Deals_CompanyID       ON Deals(CompanyID);
CREATE NONCLUSTERED INDEX idx_DealTiers_DealID      ON DealTiers(DealID);
CREATE NONCLUSTERED INDEX idx_Bookings_UserID       ON Bookings(UserID);
CREATE NONCLUSTERED INDEX idx_Bookings_DealID       ON Bookings(DealID);
CREATE NONCLUSTERED INDEX idx_PriceHistory_DealID   ON PriceHistory(DealID);
CREATE NONCLUSTERED INDEX idx_PastDeals_UserID      ON PastDeals(UserID);
CREATE NONCLUSTERED INDEX idx_LoyaltyMembers_CompanyID ON LoyaltyMembers(CompanyID);
GO

-- ============================================================
--                        TRIGGERS
-- ============================================================

-- ------------------------------------------------------------
-- T1: AFTER UPDATE on Deals - Price History
-- ------------------------------------------------------------
CREATE TRIGGER trg_PriceHistory
ON Deals
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(BasePrice) RETURN;

    INSERT INTO PriceHistory (
        DealID, OldBasePrice, NewBasePrice,
        EconomyMultiplier, DeluxeMultiplier, LuxuryMultiplier,
        ChangedBy, ChangedAt
    )
    SELECT
        i.DealID, d.BasePrice, i.BasePrice,
        (SELECT PriceMultiplier FROM DealTiers WHERE DealID = i.DealID AND TierName = 'Economy' AND IsActive = 1),
        (SELECT PriceMultiplier FROM DealTiers WHERE DealID = i.DealID AND TierName = 'Deluxe'  AND IsActive = 1),
        (SELECT PriceMultiplier FROM DealTiers WHERE DealID = i.DealID AND TierName = 'Luxury'  AND IsActive = 1),
        SYSTEM_USER, GETDATE()
    FROM inserted i
    INNER JOIN deleted d ON i.DealID = d.DealID
    WHERE i.BasePrice <> d.BasePrice;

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
-- T2: AFTER INSERT on Bookings - Capacity Guard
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

    UPDATE d
    SET d.SeatsBooked = d.SeatsBooked + i.NumberOfPeople
    FROM Deals d
    INNER JOIN inserted i ON d.DealID = i.DealID;
END;
GO

-- ------------------------------------------------------------
-- T3: AFTER INSERT on Bookings - Past Deal Snapshot
-- ------------------------------------------------------------
CREATE TRIGGER trg_PastDealSnapshot
ON Bookings
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO PastDeals (
        UserID, DealID, BookingID,
        SnapshotDealName, SnapshotDestination,
        SnapshotBasePrice, SnapshotTierName,
        BookingStartDate, BookingEndDate,
        SnapshotDate
    )
    SELECT
        i.UserID, i.DealID, i.BookingID,
        d.DealName, d.Destination,
        d.BasePrice, t.TierName,
        i.BookingStartDate, i.BookingEndDate,
        GETDATE()
    FROM inserted i
    INNER JOIN Deals     d ON i.DealID = d.DealID
    INNER JOIN DealTiers t ON i.TierID = t.TierID;
END;
GO

-- ------------------------------------------------------------
-- T4: AFTER INSERT on Bookings - Loyalty Check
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

    INSERT INTO AuditLogs (EventType, Description, PerformedBy)
    SELECT
        'LoyaltyAwarded',
        'UserID ' + CAST(i.UserID AS NVARCHAR) +
        ' awarded loyalty status with CompanyID ' + CAST(d.CompanyID AS NVARCHAR),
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
--                    STORED PROCEDURES
-- ============================================================

-- ------------------------------------------------------------
-- SP1: Auto Expire Deals
-- ------------------------------------------------------------
CREATE PROCEDURE sp_AutoExpireDeals
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE Deals
    SET IsActive = 0
    WHERE EndDate IS NOT NULL
      AND EndDate < CAST(GETDATE() AS DATE)
      AND IsActive = 1
      AND IsDeleted = 0;

    INSERT INTO AuditLogs (EventType, Description, PerformedBy)
    SELECT
        'DealExpired',
        'DealID ' + CAST(DealID AS NVARCHAR) + ' (' + DealName + ') auto-expired on ' +
        CAST(GETDATE() AS NVARCHAR),
        'SYSTEM'
    FROM Deals
    WHERE EndDate IS NOT NULL
      AND EndDate < CAST(GETDATE() AS DATE)
      AND IsActive = 0
      AND IsDeleted = 0;
END;
GO

-- ------------------------------------------------------------
-- SP2: Book a Trip
-- ------------------------------------------------------------
CREATE PROCEDURE sp_BookTrip
    @UserID             INT,
    @DealID             INT,
    @TierID             INT,
    @NumberOfPeople     INT,
    @RelationshipType   NVARCHAR(20),
    @FinalPrice         DECIMAL(18,2),
    @BookingStartDate   DATE,
    @BookingEndDate     DATE
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO Bookings (
            UserID, DealID, TierID, NumberOfPeople,
            RelationshipType, FinalPrice, Status,
            BookingStartDate, BookingEndDate
        )
        VALUES (
            @UserID, @DealID, @TierID, @NumberOfPeople,
            @RelationshipType, @FinalPrice, 'Confirmed',
            @BookingStartDate, @BookingEndDate
        );
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- ------------------------------------------------------------
-- SP3: Utilization Report
-- ------------------------------------------------------------
CREATE PROCEDURE sp_UtilizationReport
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        d.DealID, d.DealName, d.Destination,
        c.CompanyName,
        d.MaxCapacity, d.SeatsBooked,
        (d.MaxCapacity - d.SeatsBooked) AS SeatsRemaining,
        CAST(d.SeatsBooked AS DECIMAL(18,2)) /
        CAST(d.MaxCapacity AS DECIMAL(18,2)) * 100 AS UtilizationPct
    FROM Deals d
    INNER JOIN Companies c ON d.CompanyID = c.CompanyID
    WHERE d.IsDeleted = 0
    ORDER BY UtilizationPct DESC;
END;
GO

-- ------------------------------------------------------------
-- SP4: Update Company Discounts (UPSERT)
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
        INSERT INTO CompanyDiscounts (
            CompanyID, GroupThreshold, GroupDiscountRate,
            FamilyDiscountRate, FriendsDiscountRate
        )
        VALUES (@CompanyID, @GroupThreshold, @GroupRate, @FamilyRate, @FriendsRate);
END;
GO

-- ============================================================
--                          VIEWS
-- ============================================================

CREATE VIEW vw_TrendingDestinations AS
    SELECT d.Destination, COUNT(b.BookingID) AS TotalBookings
    FROM Bookings b
    INNER JOIN Deals d ON b.DealID = d.DealID
    WHERE b.Status = 'Confirmed' AND b.IsDeleted = 0
    GROUP BY d.Destination;
GO

CREATE VIEW vw_GrossRevenue AS
    SELECT SUM(FinalPrice) AS TotalRevenue, COUNT(BookingID) AS TotalBookings
    FROM Bookings
    WHERE Status = 'Confirmed' AND IsDeleted = 0;
GO

CREATE VIEW vw_TopVendor AS
    SELECT
        c.CompanyID, c.CompanyName,
        COUNT(b.BookingID)  AS TotalBookings,
        SUM(b.FinalPrice)   AS TotalRevenue
    FROM Bookings b
    INNER JOIN Deals     d ON b.DealID     = d.DealID
    INNER JOIN Companies c ON d.CompanyID  = c.CompanyID
    WHERE b.Status = 'Confirmed' AND b.IsDeleted = 0 AND c.IsDeleted = 0
    GROUP BY c.CompanyID, c.CompanyName;
GO

CREATE VIEW vw_DealComparison AS
    SELECT
        Destination,
        MIN(BasePrice) AS CheapestDeal,
        MAX(BasePrice) AS MostExpensiveDeal,
        COUNT(DealID)  AS TotalDealsAvailable
    FROM Deals
    WHERE IsActive = 1 AND IsDeleted = 0
    GROUP BY Destination;
GO

CREATE VIEW vw_GlobalStats AS
    SELECT
        u.UserID, u.Username, u.Email,
        b.BookingID, b.BookingDate, b.FinalPrice,
        b.BookingStartDate, b.BookingEndDate,
        b.Status AS BookingStatus,
        d.DealName, d.Destination, d.BasePrice,
        t.TierName, c.CompanyName
    FROM Bookings   b
    INNER JOIN Users        u ON b.UserID    = u.UserID
    INNER JOIN Deals        d ON b.DealID    = d.DealID
    INNER JOIN DealTiers    t ON b.TierID    = t.TierID
    INNER JOIN Companies    c ON d.CompanyID = c.CompanyID
    WHERE b.IsDeleted = 0 AND u.IsDeleted = 0
      AND d.IsDeleted = 0 AND c.IsDeleted = 0;
GO

CREATE VIEW vw_DisputePortal AS
    SELECT
        b.BookingID, u.Username, u.Email,
        d.DealName, d.Destination, c.CompanyName,
        b.FinalPrice, b.BookingDate,
        b.BookingStartDate, b.BookingEndDate,
        b.Status, b.IsDeleted AS BookingDeleted
    FROM Bookings   b
    INNER JOIN Users        u ON b.UserID    = u.UserID
    INNER JOIN Deals        d ON b.DealID    = d.DealID
    INNER JOIN Companies    c ON d.CompanyID = c.CompanyID
    WHERE b.Status = 'Flagged' OR b.IsDeleted = 1;
GO

-- ============================================================
--                        END OF SCRIPT
-- ============================================================
PRINT 'TripPlannerSystem database created successfully!';
