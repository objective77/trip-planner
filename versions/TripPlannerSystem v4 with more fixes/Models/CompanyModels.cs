namespace TripPlannerSystem.Models
{
    public class Company
    {
        public int CompanyID { get; set; }
        public string CompanyName { get; set; } = "";
        public string Email { get; set; } = "";
        public string? Description { get; set; }
        public string? LogoPath { get; set; }
        public string? PhoneNumber { get; set; }
        public string? RegistrationNumber { get; set; }
        public string? Address { get; set; }
        public bool IsDeleted { get; set; }
        public DateTime CreatedAt { get; set; }
    }

    public class EditCompanyProfileViewModel
    {
        public string CompanyName { get; set; } = "";
        public string Email { get; set; } = "";
        public string? Description { get; set; }
        public string? PhoneNumber { get; set; }
        public string? RegistrationNumber { get; set; }
        public string? Address { get; set; }
        public IFormFile? LogoFile { get; set; }
        public string? ExistingLogoPath { get; set; }
    }

    // Company booking view model
    public class CompanyBookingViewModel
    {
        public int BookingID { get; set; }
        public string DealName { get; set; } = "";
        public string Destination { get; set; } = "";
        public string TierName { get; set; } = "";
        public string Username { get; set; } = "";
        public string Email { get; set; } = "";
        public string? PhoneNumber { get; set; }
        public string? DietaryPreferences { get; set; }
        public string? CityOfResidence { get; set; }
        public int NumberOfPeople { get; set; }
        public string RelationshipType { get; set; } = "";
        public decimal FinalPrice { get; set; }
        public DateTime BookingStartDate { get; set; }
        public DateTime BookingEndDate { get; set; }
        public DateTime BookingDate { get; set; }
        public string Status { get; set; } = "";
    }
}