namespace TripPlannerSystem.Models
{
    // Base User class (OOP Inheritance base)
    public class AppUser
    {
        public int UserID { get; set; }
        public string Username { get; set; } = "";
        public string Email { get; set; } = "";
        public string Role { get; set; } = "";
        public bool IsDeleted { get; set; }
        public bool IsSystemDefined { get; set; }
        public DateTime CreatedAt { get; set; }
    }

    // Traveler inherits from AppUser
    public class Traveler : AppUser
    {
        public string? PhoneNumber { get; set; }
        public string? DietaryPreferences { get; set; }
        public DateTime? DateOfBirth { get; set; }
        public string? CityOfResidence { get; set; }

        public Traveler() { Role = "Traveler"; }
    }

    // Admin inherits from AppUser
    public class Admin : AppUser
    {
        public Admin() { Role = "Admin"; }
    }

    // ViewModels for forms
    public class SignUpViewModel
    {
        public string Username { get; set; } = "";
        public string Email { get; set; } = "";
        public string Password { get; set; } = "";
        public string ConfirmPassword { get; set; } = "";
        public string Role { get; set; } = "Traveler";

        // Traveler-only fields
        public string? PhoneNumber { get; set; }
        public string? DietaryPreferences { get; set; }
        public DateTime? DateOfBirth { get; set; }
        public string? CityOfResidence { get; set; }

        // Company-only fields
        public string? CompanyName { get; set; }
        public string? CompanyPhone { get; set; }
        public string? RegistrationNumber { get; set; }
        public string? Address { get; set; }
    }

    public class LoginViewModel
    {
        public string Email { get; set; } = "";
        public string Password { get; set; } = "";
    }

    public class AddAdminViewModel
    {
        public string Username { get; set; } = "";
        public string Email { get; set; } = "";
        public string Password { get; set; } = "";
        public string ConfirmPassword { get; set; } = "";
    }

    // Traveler info shown to company (no sensitive data)
    public class TravelerBookingInfo
    {
        public string Username { get; set; } = "";
        public string Email { get; set; } = "";
        public string? PhoneNumber { get; set; }
        public string? DietaryPreferences { get; set; }
        public string? CityOfResidence { get; set; }
    }
}