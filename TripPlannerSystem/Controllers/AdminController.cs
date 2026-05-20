using Microsoft.AspNetCore.Mvc;
using TripPlannerSystem.Helpers;
using TripPlannerSystem.Models;
using TripPlannerSystem.Services;

namespace TripPlannerSystem.Controllers
{
    public class AdminController : Controller
    {
        private readonly DatabaseService _db;
        public AdminController(DatabaseService db) { _db = db; }

        private bool IsAdmin() => SessionHelper.IsRole(HttpContext.Session, "Admin");
        private IActionResult DenyAccess() => RedirectToAction("Login", "Auth");

        public IActionResult Dashboard()
        {
            if (!IsAdmin()) return DenyAccess();
            ViewBag.Stats = _db.GetSystemStats();
            ViewBag.Username = HttpContext.Session.GetString(SessionHelper.Username);
            return View();
        }

        // ── VIEW USERS ───────────────────────────────────────────────────────
        public IActionResult Users()
        {
            if (!IsAdmin()) return DenyAccess();
            var users = _db.GetAllUsers();
            return View(users);
        }

        // ── VIEW COMPANIES ───────────────────────────────────────────────────
        public IActionResult Companies()
        {
            if (!IsAdmin()) return DenyAccess();
            var companies = _db.GetAllCompanies();
            return View(companies);
        }

        // ── DELETE USER ──────────────────────────────────────────────────────
        [HttpPost]
        public IActionResult DeleteUser(int userID)
        {
            if (!IsAdmin()) return DenyAccess();
            var (success, message) = _db.SoftDeleteUser(userID);
            TempData[success ? "Success" : "Error"] = message;
            return RedirectToAction("Users");
        }

        // ── DELETE COMPANY ───────────────────────────────────────────────────
        [HttpPost]
        public IActionResult DeleteCompany(int companyID)
        {
            if (!IsAdmin()) return DenyAccess();
            bool ok = _db.SoftDeleteCompany(companyID);
            if (!ok)
                TempData["Error"] = "Cannot delete a system-defined company.";
            else
                TempData["Success"] = "Company removed successfully.";
            return RedirectToAction("Companies");
        }

        // ── ADD ADMIN ────────────────────────────────────────────────────────
        [HttpGet]
        public IActionResult AddAdmin()
        {
            if (!IsAdmin()) return DenyAccess();
            return View(new AddAdminViewModel());
        }

        [HttpPost]
        public IActionResult AddAdmin(AddAdminViewModel vm)
        {
            if (!IsAdmin()) return DenyAccess();
            if (_db.UsernameExists(vm.Username))
            {
                ViewBag.Error = "This username is already taken.";
                return View(vm);
            }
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
            string hash = BCrypt.Net.BCrypt.HashPassword(vm.Password);
            bool ok = _db.AddAdmin(vm.Username, vm.Email, hash);
            if (!ok)
            {
                ViewBag.Error = "Email or username already exists.";
                return View(vm);
            }
            TempData["Success"] = $"Admin account for '{vm.Username}' created successfully.";
            return RedirectToAction("Dashboard");
        }
    }
}