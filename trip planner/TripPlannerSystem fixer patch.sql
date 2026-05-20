USE TripPlannerSystem;
GO

-- ── 1. DROP DiscountRules (redundant with CompanyDiscounts) ──
DROP TABLE IF EXISTS DiscountRules;
GO

-- ── 2. REMOVE BudgetLimit from Users ─────────────────────────
ALTER TABLE Users
DROP COLUMN BudgetLimit;
GO

-- ── 3. ADD Pending to Bookings Status constraint ──────────────
ALTER TABLE Bookings
DROP CONSTRAINT IF EXISTS CK__Bookings__Status;
GO

ALTER TABLE Bookings
ADD CONSTRAINT chk_BookingStatus 
CHECK (Status IN ('Pending', 'Confirmed', 'Flagged', 'Cancelled'));
GO

-- ── 4. UNIQUE constraint on Reviews (UserID, DealID) ─────────
ALTER TABLE Reviews
ADD CONSTRAINT uq_UserDealReview UNIQUE (UserID, DealID);
GO

-- ── 5. FIX AuditLogs EventType constraint ────────────────────
ALTER TABLE AuditLogs
DROP CONSTRAINT IF EXISTS CK__AuditLogs__EventType;
GO

ALTER TABLE AuditLogs
ADD CONSTRAINT chk_AuditEventType
CHECK (EventType IN (
    'Login',
    'Logout',
    'Error',
    'PriceChange',
    'SystemEvent',
    'DealExpired',
    'LoyaltyAwarded',
    'BookingConfirmed',
    'BookingCancelled',
    'DiscountApplied'
));
GO

PRINT 'Database patch applied successfully.';


--small fixes

USE TripPlannerSystem;
UPDATE Deals SET IsActive = 1 WHERE IsDeleted = 0;



USE TripPlannerSystem;
SELECT DealID, DealName, CompanyID, IsActive FROM Deals;





USE TripPlannerSystem;

-- Delete seed data deals (fake ones with placeholder data)
DELETE FROM DealTiers WHERE DealID IN (1, 2);
DELETE FROM Deals WHERE DealID IN (1, 2);

-- Delete duplicate Murree explorations, keep only DealID 7 (the active one)
DELETE FROM DealTiers WHERE DealID IN (5, 6, 8);
DELETE FROM Deals WHERE DealID IN (5, 6, 8);

-- Delete duplicate Lahore Heritage Flash Sale, keep only DealID 4
DELETE FROM DealTiers WHERE DealID IN (2);


SELECT DealID, DealName, CompanyID, IsActive FROM Deals;


USE TripPlannerSystem;
UPDATE Deals SET StartDate = '2026-05-01', EndDate = '2026-12-31' WHERE DealID = 4;


USE TripPlannerSystem;
SELECT DealID, DealName, IsActive, IsDeleted, StartDate, EndDate FROM Deals;

USE TripPlannerSystem;
SELECT * FROM DealTiers;






--=======
USE TripPlannerSystem;

-- Fix Lahore Heritage IsActive
UPDATE Deals SET IsActive = 1 WHERE DealID = 4;

-- Add missing tiers for Hunza Valley Explorer (DealID 3)
INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, IsActive)
VALUES 
(3, 'Economy', 1.00, 1),
(3, 'Deluxe',  1.30, 1),
(3, 'Luxury',  1.80, 1);

-- Add missing tiers for Lahore Heritage (DealID 4)
INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, IsActive)
VALUES 
(4, 'Economy', 1.00, 1),
(4, 'Deluxe',  1.25, 1),
(4, 'Luxury',  1.70, 1);



USE TripPlannerSystem;

-- Fix the existing past date
UPDATE Deals 
SET StartDate = '2026-06-01', EndDate = '2026-12-31' 
WHERE StartDate < CAST(GETDATE() AS DATE) AND StartDate IS NOT NULL;

-- Now add the constraint
ALTER TABLE Deals
ADD CONSTRAINT chk_StartDateNotPast 
CHECK (StartDate IS NULL OR StartDate >= CAST(GETDATE() AS DATE));




USE TripPlannerSystem;

-- Add TripDurationDays to Deals
ALTER TABLE Deals
ADD TripDurationDays INT NOT NULL DEFAULT 1;

-- Add booking dates to Bookings
ALTER TABLE Bookings
ADD BookingStartDate DATE NOT NULL DEFAULT GETDATE(),
    BookingEndDate   DATE NOT NULL DEFAULT GETDATE();

-- Constraint: duration must be at least 1 day
ALTER TABLE Deals
ADD CONSTRAINT chk_TripDuration CHECK (TripDurationDays >= 1);

-- Constraint: end date must be after start date in bookings
ALTER TABLE Bookings
ADD CONSTRAINT chk_BookingDates CHECK (BookingEndDate >= BookingStartDate);

PRINT 'Done!';

--///////////////////////////





USE TripPlannerSystem;
GO

ALTER PROCEDURE sp_BookTrip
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
        INSERT INTO Bookings (UserID, DealID, TierID, NumberOfPeople, 
            RelationshipType, FinalPrice, Status, BookingStartDate, BookingEndDate)
        VALUES (@UserID, @DealID, @TierID, @NumberOfPeople,
            @RelationshipType, @FinalPrice, 'Confirmed', @BookingStartDate, @BookingEndDate);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

--/////////////////////////////////////////////


USE TripPlannerSystem;

ALTER TABLE PastDeals
ADD BookingStartDate DATE NOT NULL DEFAULT GETDATE(),
    BookingEndDate   DATE NOT NULL DEFAULT GETDATE();


USE TripPlannerSystem;
GO

ALTER TRIGGER trg_PastDealSnapshot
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


-------------------------------------------------------------
USE TripPlannerSystem;
GO

ALTER PROCEDURE sp_BookTrip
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
        INSERT INTO Bookings (UserID, DealID, TierID, NumberOfPeople, 
            RelationshipType, FinalPrice, Status, BookingStartDate, BookingEndDate)
        VALUES (@UserID, @DealID, @TierID, @NumberOfPeople,
            @RelationshipType, @FinalPrice, 'Confirmed', @BookingStartDate, @BookingEndDate);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


--------------------------------------------------------------

USE TripPlannerSystem;

ALTER TABLE Users
ADD PhoneNumber    NVARCHAR(13)    NULL,
    DateOfBirth    DATE            NULL,
    CityOfResidence NVARCHAR(100)  NULL;
GO
---------------------------------------------------------------
USE TripPlannerSystem;

ALTER TABLE Companies
ADD PhoneNumber        NVARCHAR(13)    NULL,
    RegistrationNumber NVARCHAR(100)   NULL,
    Address            NVARCHAR(300)   NULL;
GO

--------------------------------------------------------------
USE TripPlannerSystem;

ALTER TABLE DealTiers
ADD Benefits NVARCHAR(500) NULL;
GO

---------------------------------------------------------------

USE TripPlannerSystem;
GO

-- Function 1: Calculate final price
CREATE FUNCTION fn_CalculateFinalPrice
(
    @BasePrice      DECIMAL(18,2),
    @Multiplier     DECIMAL(18,2),
    @NumberOfPeople INT
)
RETURNS DECIMAL(18,2)
AS
BEGIN
    RETURN @BasePrice * @Multiplier * @NumberOfPeople
END
GO

-- Function 2: Get available seats for a deal
CREATE FUNCTION fn_GetAvailableSeats
(
    @DealID INT
)
RETURNS INT
AS
BEGIN
    DECLARE @Available INT
    SELECT @Available = MaxCapacity - SeatsBooked
    FROM Deals
    WHERE DealID = @DealID AND IsDeleted = 0
    RETURN @Available
END
GO

----------------------------------------------------------
USE TripPlannerSystem;
GO

CREATE VIEW vw_CompanyBookings AS
    SELECT
        b.BookingID,
        c.CompanyID,
        c.CompanyName,
        d.DealID,
        d.DealName,
        d.Destination,
        t.TierName,
        u.Username,
        u.Email,
        u.PhoneNumber,
        u.DietaryPreferences,
        u.CityOfResidence,
        b.NumberOfPeople,
        b.RelationshipType,
        b.FinalPrice,
        b.BookingStartDate,
        b.BookingEndDate,
        b.BookingDate,
        b.Status
    FROM Bookings b
    INNER JOIN Users        u ON b.UserID    = u.UserID
    INNER JOIN Deals        d ON b.DealID    = d.DealID
    INNER JOIN DealTiers    t ON b.TierID    = t.TierID
    INNER JOIN Companies    c ON d.CompanyID = c.CompanyID
    WHERE b.IsDeleted = 0
      AND u.IsDeleted = 0
      AND d.IsDeleted = 0
      AND c.IsDeleted = 0;
GO

-----------------------------------------------------------
USE TripPlannerSystem;
GO

CREATE PROCEDURE sp_GetCompanyBookings
    @CompanyID INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        b.BookingID,
        d.DealName,
        d.Destination,
        t.TierName,
        u.Username,
        u.Email,
        u.PhoneNumber,
        u.DietaryPreferences,
        u.CityOfResidence,
        b.NumberOfPeople,
        b.RelationshipType,
        b.FinalPrice,
        b.BookingStartDate,
        b.BookingEndDate,
        b.BookingDate,
        b.Status
    FROM Bookings b
    INNER JOIN Users        u ON b.UserID    = u.UserID
    INNER JOIN Deals        d ON b.DealID    = d.DealID
    INNER JOIN DealTiers    t ON b.TierID    = t.TierID
    WHERE d.CompanyID = @CompanyID
      AND b.IsDeleted = 0
      AND u.IsDeleted = 0
      AND d.IsDeleted = 0
    ORDER BY b.BookingDate DESC;
END
GO

-------------------------------------------------------------
USE TripPlannerSystem;
GO

-- Trigger on Users INSERT: check email doesn't exist in Companies
CREATE TRIGGER trg_UniqueEmailOnUserInsert
ON Users
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN Companies c ON LOWER(i.Email) = LOWER(c.Email)
    )
    BEGIN
        RAISERROR('This email is already registered as a Company account.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO

-- Trigger on Companies INSERT: check email doesn't exist in Users
CREATE TRIGGER trg_UniqueEmailOnCompanyInsert
ON Companies
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN Users u ON LOWER(i.Email) = LOWER(u.Email)
    )
    BEGIN
        RAISERROR('This email is already registered as a Traveler or Admin account.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO

-------------------------------------------------------------------------
USE TripPlannerSystem;

ALTER TABLE Companies
ADD IsSystemDefined BIT NOT NULL DEFAULT 0;

-------------------------------------------------------------------------
USE TripPlannerSystem;

-- Make SafarNama Official system defined
UPDATE Companies 
SET IsSystemDefined = 1 
WHERE Email = 'official@safarnama.pk';

-- Get the CompanyID (run this to check)
SELECT CompanyID,IsSystemDefined FROM Companies WHERE Email = 'official@safarnama.pk';

-------------------------------------------------------------------------

USE TripPlannerSystem;

-- ── DEAL 1: Hunza Valley ─────────────────────────────────────────────
INSERT INTO Deals (CompanyID, DealName, Destination, Description, BasePrice, MaxCapacity, TripDurationDays, IsActive)
VALUES (5, 'Hunza Valley Explorer', 'Hunza',
'A breathtaking 7-day journey through the legendary Hunza Valley. Includes visits to Baltit Fort, Attabad Lake, and Eagle''s Nest viewpoint. Transport from Islamabad, accommodation, and guided tours included.',
18000.00, 30, 7, 1);

INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, Benefits, IsActive)
VALUES
(SCOPE_IDENTITY(), 'Economy', 1.00, 'Shared van transport
3-star guesthouse
Breakfast only
Group guided tour', 1),
(SCOPE_IDENTITY(), 'Deluxe', 1.40, 'Private car transport
4-star hotel
Breakfast and dinner
Private guided tour', 1),
(SCOPE_IDENTITY(), 'Luxury', 1.90, 'Private luxury SUV
5-star resort
All meals included
Personal guide and photographer', 1);

-- ── DEAL 2: Murree & Nathiagali ──────────────────────────────────────
INSERT INTO Deals (CompanyID, DealName, Destination, Description, BasePrice, MaxCapacity, TripDurationDays, IsActive)
VALUES (5, 'Murree & Nathiagali Retreat', 'Murree',
'A refreshing 4-day escape to the cool pine forests of Murree and Nathiagali. Perfect for families and groups. Includes Mall Road visit, Patriata chairlift, and Nathiagali forest walk.',
9000.00, 25, 4, 1);

INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, Benefits, IsActive)
VALUES
(SCOPE_IDENTITY(), 'Economy', 1.00, 'Shared coaster transport
3-star hotel
Breakfast only
Self-guided exploration', 1),
(SCOPE_IDENTITY(), 'Deluxe', 1.35, 'Private car transport
4-star hotel
Breakfast and dinner
Guided city tour', 1),
(SCOPE_IDENTITY(), 'Luxury', 1.80, 'Private luxury car
5-star boutique hotel
All meals included
Personal guide and all entry tickets', 1);

-- ── DEAL 3: Lahore Heritage Tour ─────────────────────────────────────
INSERT INTO Deals (CompanyID, DealName, Destination, Description, BasePrice, MaxCapacity, TripDurationDays, IsActive)
VALUES (5, 'Lahore Heritage & Food Tour', 'Lahore',
'A 3-day deep dive into the heart of Lahore. Visit Badshahi Mosque, Lahore Fort, Walled City, and finish with a legendary Food Street experience. Perfect for history and food lovers.',
6000.00, 40, 3, 1);

INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, Benefits, IsActive)
VALUES
(SCOPE_IDENTITY(), 'Economy', 1.00, 'Shared transport within city
3-star hotel
Breakfast only
Group tour guide', 1),
(SCOPE_IDENTITY(), 'Deluxe', 1.30, 'Private car within city
4-star hotel
Breakfast and dinner
Private guide and Food Street dinner', 1),
(SCOPE_IDENTITY(), 'Luxury', 1.75, 'Private luxury car
5-star hotel
All meals including Food Street feast
VIP access and personal historian guide', 1);

-- ── DEAL 4: Swat Valley ──────────────────────────────────────────────
INSERT INTO Deals (CompanyID, DealName, Destination, Description, BasePrice, MaxCapacity, TripDurationDays, IsActive)
VALUES (5, 'Swat Valley Adventure', 'Swat',
'Discover the Switzerland of Pakistan on this 5-day Swat Valley adventure. Includes Mingora bazaar, Malam Jabba ski resort visit, Fizagat Park, and Marghazar White Palace.',
12000.00, 20, 5, 1);

INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, Benefits, IsActive)
VALUES
(SCOPE_IDENTITY(), 'Economy', 1.00, 'Shared coaster transport
3-star hotel
Breakfast only
Group guided tour', 1),
(SCOPE_IDENTITY(), 'Deluxe', 1.40, 'Private car transport
4-star hotel
Breakfast and dinner
Private guide', 1),
(SCOPE_IDENTITY(), 'Luxury', 1.85, 'Private luxury SUV
5-star resort
All meals included
Personal guide, ski equipment rental included', 1);

-- ── DEAL 5: Skardu & Deosai ──────────────────────────────────────────
INSERT INTO Deals (CompanyID, DealName, Destination, Description, BasePrice, MaxCapacity, TripDurationDays, IsActive)
VALUES (5, 'Skardu & Deosai Plains', 'Skardu',
'An epic 8-day expedition to Skardu and the magical Deosai National Park. One of the highest plateaus in the world. Includes Shangrila Resort visit, Satpara Lake, Upper Kachura Lake and Deosai jeep safari.',
25000.00, 15, 8, 1);

INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, Benefits, IsActive)
VALUES
(SCOPE_IDENTITY(), 'Economy', 1.00, 'Shared jeep transport
3-star guesthouse
Breakfast only
Group guided tour', 1),
(SCOPE_IDENTITY(), 'Deluxe', 1.45, 'Private jeep transport
4-star hotel
Breakfast and dinner
Private guide and Deosai jeep safari', 1),
(SCOPE_IDENTITY(), 'Luxury', 2.00, 'Private luxury jeep
Shangrila Resort stay
All meals included
Personal guide, jeep safari, and all park fees', 1);

-- ── DEAL 6: Peshawar Cultural Tour ───────────────────────────────────
INSERT INTO Deals (CompanyID, DealName, Destination, Description, BasePrice, MaxCapacity, TripDurationDays, IsActive)
VALUES (5, 'Peshawar Cultural Experience', 'Peshawar',
'A 3-day immersive cultural tour of one of Pakistan oldest cities. Explore Qissa Khwani Bazaar, Mahabat Khan Mosque, Peshawar Museum, and the ancient Khyber Pass.',
7500.00, 30, 3, 1);

INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, Benefits, IsActive)
VALUES
(SCOPE_IDENTITY(), 'Economy', 1.00, 'Shared transport
3-star hotel
Breakfast only
Group tour guide', 1),
(SCOPE_IDENTITY(), 'Deluxe', 1.35, 'Private car
4-star hotel
Breakfast and dinner
Private cultural guide', 1),
(SCOPE_IDENTITY(), 'Luxury', 1.80, 'Private luxury car
5-star hotel
All meals included
Personal historian guide and VIP bazaar experience', 1);

-- ── DEAL 7: Gwadar Coastal Escape ────────────────────────────────────
INSERT INTO Deals (CompanyID, DealName, Destination, Description, BasePrice, MaxCapacity, TripDurationDays, IsActive)
VALUES (5, 'Gwadar Coastal Escape', 'Gwadar',
'A stunning 4-day coastal getaway to the blue waters of Gwadar. Visit Hammerhead Point, Kund Malir Beach, Ormara, and enjoy fresh seafood by the Arabian Sea.',
11000.00, 20, 4, 1);

INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, Benefits, IsActive)
VALUES
(SCOPE_IDENTITY(), 'Economy', 1.00, 'Shared transport
3-star hotel
Breakfast only
Group coastal tour', 1),
(SCOPE_IDENTITY(), 'Deluxe', 1.40, 'Private car
4-star beachside hotel
Breakfast and seafood dinner
Private coastal guide', 1),
(SCOPE_IDENTITY(), 'Luxury', 1.90, 'Private luxury car
5-star beachside resort
All meals including seafood feast
Personal guide and boat tour included', 1);

PRINT 'SafarNama Official deals inserted successfully!';



---------------------------------------------------------------------

USE TripPlannerSystem;

SELECT TABLE_NAME, CONSTRAINT_NAME
FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
WHERE CONSTRAINT_TYPE = 'UNIQUE'
AND TABLE_NAME IN ('Users', 'Companies');

---------------------------------------------------------------------
USE TripPlannerSystem;

-- Drop unique constraints from Users
ALTER TABLE Users DROP CONSTRAINT UQ__Users__A9D105342B031C13;
ALTER TABLE Users DROP CONSTRAINT UQ__Users__536C85E42F880FF3;

USE TripPlannerSystem;

ALTER TABLE Companies DROP CONSTRAINT UQ__Companie__A9D10534454B830C;
ALTER TABLE Companies DROP CONSTRAINT UQ__Companie__9BCE05DCF502D095;


