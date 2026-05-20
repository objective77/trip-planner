using Microsoft.AspNetCore.Mvc;
using TripPlannerSystem.Helpers;
using TripPlannerSystem.Models;
using TripPlannerSystem.Services;

namespace TripPlannerSystem.Controllers
{
    public class AuthController : Controller
    {
        private readonly DatabaseService _db;
        public AuthController(DatabaseService db) { _db = db; }

        // ── SIGNUP ───────────────────────────────────────────────────────────
        [HttpGet]
        public IActionResult SignUp()
        {
            if (SessionHelper.IsLoggedIn(HttpContext.Session))
                return RedirectToDashboard();
            return View(new SignUpViewModel());
        }

        [HttpPost]
        public IActionResult SignUp(SignUpViewModel vm)
        {
            // ── Password validation ──────────────────────────────────────────
            if (vm.Password.Length < 8 || !vm.Password.Any(char.IsDigit))
            {
                ViewBag.Error = "Password must be at least 8 characters and contain at least one digit.";
                return View(vm);
            }

            if (vm.Password != vm.ConfirmPassword)
            {
                ViewBag.Error = "Passwords do not match.";
                return View(vm);
            }

            // ── Cross-table email uniqueness check ───────────────────────────────
            if (_db.EmailExistsAnywhere(vm.Email))
            {
                ViewBag.Error = "This email is already registered in the system. Please use a different email.";
                return View(vm);
            }

            string hash = BCrypt.Net.BCrypt.HashPassword(vm.Password);

            if (vm.Role == "Company")
            {
                // ── Company validation ───────────────────────────────────────
                if (string.IsNullOrWhiteSpace(vm.CompanyName))
                {
                    ViewBag.Error = "Company name is required.";
                    return View(vm);
                }

                if (_db.CompanyNameExists(vm.CompanyName))
                {
                    ViewBag.Error = "This company name is already registered. Please choose a different one.";
                    return View(vm);
                }

                if (!string.IsNullOrWhiteSpace(vm.CompanyPhone) && !IsValidPhone(vm.CompanyPhone))
                {
                    ViewBag.Error = "Phone number must start with +92 followed by 10 digits.";
                    return View(vm);
                }

                bool ok = _db.RegisterCompany(
                    vm.CompanyName, vm.Email, hash,
                    vm.CompanyPhone, vm.RegistrationNumber, vm.Address);

                if (!ok) { ViewBag.Error = "Email or company name already exists."; return View(vm); }
            }
            else
            {
                // ── Traveler validation ──────────────────────────────────────
                if (string.IsNullOrWhiteSpace(vm.Username))
                {
                    ViewBag.Error = "Username is required.";
                    return View(vm);
                }

                if (_db.UsernameExists(vm.Username))
                {
                    ViewBag.Error = "This username is already taken. Please choose a different one.";
                    return View(vm);
                }

                if (!string.IsNullOrWhiteSpace(vm.PhoneNumber) && !IsValidPhone(vm.PhoneNumber))
                {
                    ViewBag.Error = "Phone number must start with +92 followed by 10 digits.";
                    return View(vm);
                }

                // ── Age validation (18+) ─────────────────────────────────────
                if (vm.DateOfBirth.HasValue)
                {
                    var age = DateTime.Today.Year - vm.DateOfBirth.Value.Year;
                    if (vm.DateOfBirth.Value.Date > DateTime.Today.AddYears(-age)) age--;
                    if (age < 18)
                    {
                        ViewBag.Error = "You must be at least 18 years old to register.";
                        return View(vm);
                    }
                }

                bool ok = _db.RegisterTraveler(
                    vm.Username, vm.Email, hash,
                    vm.PhoneNumber, vm.DietaryPreferences,
                    vm.DateOfBirth, vm.CityOfResidence);

                if (!ok) { ViewBag.Error = "Email or username already exists."; return View(vm); }
            }

            TempData["Success"] = "Account created! Please log in.";
            return RedirectToAction("Login");
        }

        // ── LOGIN ────────────────────────────────────────────────────────────
        [HttpGet]
        public IActionResult Login()
        {
            if (SessionHelper.IsLoggedIn(HttpContext.Session))
                return RedirectToDashboard();
            return View(new LoginViewModel());
        }

        [HttpPost]
        public IActionResult Login(LoginViewModel vm)
        {
            // ── Auto-detect role from email ───────────────────────────────────
            // Try Company first
            var company = _db.LoginCompany(vm.Email);
            if (company != null)
            {
                var companyHash = _db.GetCompanyPasswordHash(vm.Email);
                if (companyHash == null || !BCrypt.Net.BCrypt.Verify(vm.Password, companyHash))
                {
                    ViewBag.Error = "Invalid email or password.";
                    return View(vm);
                }
                SessionHelper.SetCompanySession(HttpContext.Session, company.CompanyID, company.CompanyName);
                return RedirectToAction("Dashboard", "Company");
            }

            // Try Traveler
            var traveler = _db.LoginUser(vm.Email, "Traveler");
            if (traveler != null)
            {
                var travelerHash = _db.GetUserPasswordHash(vm.Email, "Traveler");
                if (travelerHash == null || !BCrypt.Net.BCrypt.Verify(vm.Password, travelerHash))
                {
                    ViewBag.Error = "Invalid email or password.";
                    return View(vm);
                }
                SessionHelper.SetUserSession(HttpContext.Session, traveler.UserID, traveler.Username, "Traveler");
                return RedirectToAction("Dashboard", "Traveler");
            }

            // Try Admin
            var admin = _db.LoginUser(vm.Email, "Admin");
            if (admin != null)
            {
                var adminHash = _db.GetUserPasswordHash(vm.Email, "Admin");
                if (adminHash == null || !BCrypt.Net.BCrypt.Verify(vm.Password, adminHash))
                {
                    ViewBag.Error = "Invalid email or password.";
                    return View(vm);
                }
                SessionHelper.SetUserSession(HttpContext.Session, admin.UserID, admin.Username, "Admin");
                return RedirectToAction("Dashboard", "Admin");
            }

            // No account found with this email
            ViewBag.Error = "Invalid email or password.";
            return View(vm);
        }

        // ── LOGOUT ───────────────────────────────────────────────────────────
        public IActionResult Logout()
        {
            SessionHelper.ClearSession(HttpContext.Session);
            TempData["Success"] = "You have been logged out.";
            return RedirectToAction("Login");
        }

        // ── HELPERS ──────────────────────────────────────────────────────────
        private IActionResult RedirectToDashboard()
        {
            var role = HttpContext.Session.GetString(SessionHelper.UserRole);
            return role switch
            {
                "Admin" => RedirectToAction("Dashboard", "Admin"),
                "Company" => RedirectToAction("Dashboard", "Company"),
                _ => RedirectToAction("Dashboard", "Traveler")
            };
        }

        // Phone: must be +92 followed by exactly 10 digits = 13 chars total
        private bool IsValidPhone(string phone)
        {
            if (!phone.StartsWith("+92")) return false;
            var digits = phone.Substring(3);
            return digits.Length == 10 && digits.All(char.IsDigit);
        }
    }
}