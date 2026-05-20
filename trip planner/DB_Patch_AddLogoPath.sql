-- Run this ONCE in SSMS after running the main TripPlannerSystem.sql script
-- Adds the LogoPath column to the Companies table

USE TripPlannerSystem;
GO

ALTER TABLE Companies
ADD LogoPath NVARCHAR(500) NULL;
GO
