namespace TripPlannerSystem.Models
{
    public class Deal
    {
        public int DealID { get; set; }
        public int CompanyID { get; set; }
        public string CompanyName { get; set; } = "";
        public string DealName { get; set; } = "";
        public string Destination { get; set; } = "";
        public string? Description { get; set; }
        public decimal BasePrice { get; set; }
        public int MaxCapacity { get; set; }
        public int SeatsBooked { get; set; }
        public int TripDurationDays { get; set; }
        public bool IsActive { get; set; }
        public bool IsDeleted { get; set; }
        public DateTime? StartDate { get; set; }
        public DateTime? EndDate { get; set; }
        public DateTime CreatedAt { get; set; }
        public List<DealTier> Tiers { get; set; } = new();

        public int SeatsRemaining => MaxCapacity - SeatsBooked;
        public bool IsLimitedTime => EndDate.HasValue;
        public int TripDurationNights => TripDurationDays - 1;
    }

    public class DealTier
    {
        public int TierID { get; set; }
        public int DealID { get; set; }
        public string TierName { get; set; } = "";
        public decimal PriceMultiplier { get; set; }
        public string? Benefits { get; set; }
        public bool IsActive { get; set; }
    }

    public class CreateDealViewModel
    {
        public string DealName { get; set; } = "";
        public string Destination { get; set; } = "";
        public string? Description { get; set; }
        public decimal BasePrice { get; set; }
        public int MaxCapacity { get; set; }
        public int TripDurationDays { get; set; } = 1;
        public bool IsLimitedTime { get; set; }
        public DateTime? StartDate { get; set; }
        public DateTime? EndDate { get; set; }
        public decimal EconomyMultiplier { get; set; } = 1.00m;
        public decimal DeluxeMultiplier { get; set; } = 1.30m;
        public decimal LuxuryMultiplier { get; set; } = 1.80m;
        public string? EconomyBenefits { get; set; }
        public string? DeluxeBenefits { get; set; }
        public string? LuxuryBenefits { get; set; }
    }

    public class EditDealViewModel : CreateDealViewModel
    {
        public int DealID { get; set; }
    }
}