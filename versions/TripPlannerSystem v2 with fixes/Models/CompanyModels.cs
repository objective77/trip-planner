namespace TripPlannerSystem.Models
{
    public class Company
    {
        public int CompanyID { get; set; }
        public string CompanyName { get; set; } = "";
        public string Email { get; set; } = "";
        public string? Description { get; set; }
        public string? LogoPath { get; set; }
        public bool IsDeleted { get; set; }
        public DateTime CreatedAt { get; set; }
    }

    public class EditCompanyProfileViewModel
    {
        public string CompanyName { get; set; } = "";
        public string Email { get; set; } = "";
        public string? Description { get; set; }
        public IFormFile? LogoFile { get; set; }
        public string? ExistingLogoPath { get; set; }
    }
}