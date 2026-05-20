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
            if (vm.Password != vm.ConfirmPassword)
            {
                ViewBag.Error = "Passwords do not match.";
                return View(vm);
            }

            string hash = BCrypt.Net.BCrypt.HashPassword(vm.Password);

            if (vm.Role == "Company")
            {
                if (string.IsNullOrWhiteSpace(vm.CompanyName))
                {
                    ViewBag.Error = "Company name is required.";
                    return View(vm);
                }
                bool ok = _db.RegisterCompany(vm.CompanyName, vm.Email, hash);
                if (!ok)
                {
                    ViewBag.Error = "Email or company name already exists.";
                    return View(vm);
                }
            }
            else
            {
                bool ok = _db.RegisterTraveler(vm.Username, vm.Email, hash);
                if (!ok)
                {
                    ViewBag.Error = "Email or username already exists.";
                    return View(vm);
                }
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
            if (vm.Role == "Company")
            {
                var company = _db.LoginCompany(vm.Email);
                var hash = _db.GetCompanyPasswordHash(vm.Email);
                if (company == null || hash == null || !BCrypt.Net.BCrypt.Verify(vm.Password, hash))
                {
                    ViewBag.Error = "Invalid email or password.";
                    return View(vm);
                }
                SessionHelper.SetCompanySession(HttpContext.Session, company.CompanyID, company.CompanyName);
                return RedirectToAction("Dashboard", "Company");
            }
            else
            {
                var user = _db.LoginUser(vm.Email, vm.Role);
                var hash = _db.GetUserPasswordHash(vm.Email, vm.Role);
                if (user == null || hash == null || !BCrypt.Net.BCrypt.Verify(vm.Password, hash))
                {
                    ViewBag.Error = "Invalid email or password.";
                    return View(vm);
                }
                SessionHelper.SetUserSession(HttpContext.Session, user.UserID, user.Username, user.Role);
                return RedirectToDashboard();
            }
        }

        // ── LOGOUT ───────────────────────────────────────────────────────────
        public IActionResult Logout()
        {
            SessionHelper.ClearSession(HttpContext.Session);
            TempData["Success"] = "You have been logged out.";
            return RedirectToAction("Login");
        }

        // ── HELPER ───────────────────────────────────────────────────────────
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
    }
}