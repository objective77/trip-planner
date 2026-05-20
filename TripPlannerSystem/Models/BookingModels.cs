namespace TripPlannerSystem.Models
{
    public class Booking
    {
        public int BookingID { get; set; }
        public int UserID { get; set; }
        public int DealID { get; set; }
        public int TierID { get; set; }
        public string DealName { get; set; } = "";
        public string Destination { get; set; } = "";
        public string CompanyName { get; set; } = "";
        public string TierName { get; set; } = "";
        public int NumberOfPeople { get; set; }
        public string RelationshipType { get; set; } = "";
        public decimal FinalPrice { get; set; }
        public DateTime BookingDate { get; set; }
        public DateTime BookingStartDate { get; set; }
        public DateTime BookingEndDate { get; set; }
        public string Status { get; set; } = "";
    }

    public class BookingFormViewModel
    {
        public int DealID { get; set; }
        public string DealName { get; set; } = "";
        public string Destination { get; set; } = "";
        public string CompanyName { get; set; } = "";
        public decimal BasePrice { get; set; }
        public int TripDurationDays { get; set; }
        public List<DealTier> Tiers { get; set; } = new();
        public int SelectedTierID { get; set; }
        public int NumberOfPeople { get; set; } = 1;
        public string RelationshipType { get; set; } = "Solo";
        public string? DietaryPreferences { get; set; }
        public DateTime BookingStartDate { get; set; } = DateTime.Today;
        public int TripDurationNights => TripDurationDays - 1;
    }

    public class BookingConfirmationViewModel
    {
        public string DealName { get; set; } = "";
        public string Destination { get; set; } = "";
        public string CompanyName { get; set; } = "";
        public string TierName { get; set; } = "";
        public decimal BasePrice { get; set; }
        public decimal TierMultiplier { get; set; }
        public int NumberOfPeople { get; set; }
        public string RelationshipType { get; set; } = "";
        public string? DietaryPreferences { get; set; }
        public int TripDurationDays { get; set; }
        public DateTime BookingStartDate { get; set; }
        public DateTime BookingEndDate { get; set; }
        public decimal PerPersonCost => BasePrice * TierMultiplier;
        public decimal FinalPrice => PerPersonCost * NumberOfPeople;
        public int DealID { get; set; }
        public int TierID { get; set; }
        public int TripDurationNights => TripDurationDays - 1;
    }

    public class PastDeal
    {
        public int PastDealID { get; set; }
        public string SnapshotDealName { get; set; } = "";
        public string SnapshotDestination { get; set; } = "";
        public decimal SnapshotBasePrice { get; set; }
        public decimal FinalPrice { get; set; }
        public string SnapshotTierName { get; set; } = "";
        public DateTime SnapshotDate { get; set; }
        public DateTime BookingStartDate { get; set; }
        public DateTime BookingEndDate { get; set; }
    }
}