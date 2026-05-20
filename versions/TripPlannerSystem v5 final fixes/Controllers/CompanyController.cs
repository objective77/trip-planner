using Microsoft.AspNetCore.Mvc;
using TripPlannerSystem.Helpers;
using TripPlannerSystem.Models;
using TripPlannerSystem.Services;

namespace TripPlannerSystem.Controllers
{
    public class CompanyController : Controller
    {
        private readonly DatabaseService _db;
        private readonly IWebHostEnvironment _env;

        public CompanyController(DatabaseService db, IWebHostEnvironment env)
        {
            _db = db;
            _env = env;
        }

        private bool IsCompany() => SessionHelper.IsRole(HttpContext.Session, "Company");
        private IActionResult DenyAccess() => RedirectToAction("Login", "Auth");
        private int CompanyID => HttpContext.Session.GetInt32(SessionHelper.CompanyID) ?? 0;

        public IActionResult Dashboard()
        {
            if (!IsCompany()) return DenyAccess();
            var company = _db.GetCompanyByID(CompanyID);
            var deals = _db.GetDealsByCompany(CompanyID);
            ViewBag.Company = company;
            ViewBag.Deals = deals;
            return View();
        }

        // ── VIEW BOOKINGS ─────────────────────────────────────────────────────
        public IActionResult ViewBookings()
        {
            if (!IsCompany()) return DenyAccess();
            var bookings = _db.GetCompanyBookings(CompanyID);
            return View(bookings);
        }

        // ── EDIT PROFILE ─────────────────────────────────────────────────────
        [HttpGet]
        public IActionResult EditProfile()
        {
            if (!IsCompany()) return DenyAccess();
            var company = _db.GetCompanyByID(CompanyID);
            if (company == null) return DenyAccess();
            return View(new EditCompanyProfileViewModel
            {
                CompanyName = company.CompanyName,
                Email = company.Email,
                Description = company.Description,
                PhoneNumber = company.PhoneNumber,
                RegistrationNumber = company.RegistrationNumber,
                Address = company.Address,
                ExistingLogoPath = company.LogoPath
            });
        }

        [HttpPost]
        public async Task<IActionResult> EditProfile(EditCompanyProfileViewModel vm)
        {
            if (!IsCompany()) return DenyAccess();

            string? logoPath = vm.ExistingLogoPath;

            if (vm.LogoFile != null && vm.LogoFile.Length > 0)
            {
                var uploadsDir = Path.Combine(_env.WebRootPath, "uploads", "logos");
                Directory.CreateDirectory(uploadsDir);
                var fileName = $"company_{CompanyID}_{Guid.NewGuid()}{Path.GetExtension(vm.LogoFile.FileName)}";
                var filePath = Path.Combine(uploadsDir, fileName);
                using var stream = new FileStream(filePath, FileMode.Create);
                await vm.LogoFile.CopyToAsync(stream);
                logoPath = $"/uploads/logos/{fileName}";
            }

            bool ok = _db.UpdateCompanyProfile(
                CompanyID, vm.CompanyName, vm.Email,
                vm.Description, logoPath,
                vm.PhoneNumber, vm.RegistrationNumber, vm.Address);

            if (!ok)
            {
                ViewBag.Error = "Update failed. Email may already be in use.";
                return View(vm);
            }

            HttpContext.Session.SetString(SessionHelper.CompanyName, vm.CompanyName);
            TempData["Success"] = "Profile updated successfully.";
            return RedirectToAction("Dashboard");
        }

        // ── CREATE DEAL ──────────────────────────────────────────────────────
        [HttpGet]
        public IActionResult CreateDeal()
        {
            if (!IsCompany()) return DenyAccess();
            return View(new CreateDealViewModel());
        }

        [HttpPost]
        public IActionResult CreateDeal(CreateDealViewModel vm)
        {
            if (!IsCompany()) return DenyAccess();
            if (vm.IsLimitedTime)
            {
                if (vm.StartDate < DateTime.Today)
                {
                    ViewBag.Error = "Start date cannot be in the past.";
                    return View(vm);
                }
                if (vm.EndDate <= vm.StartDate)
                {
                    ViewBag.Error = "End date must be after start date.";
                    return View(vm);
                }
            }
            bool ok = _db.CreateDeal(CompanyID, vm);
            if (!ok)
            {
                ViewBag.Error = "Failed to create deal. Please try again.";
                return View(vm);
            }
            TempData["Success"] = "Deal published successfully!";
            return RedirectToAction("Dashboard");
        }

        // ── EDIT DEAL ────────────────────────────────────────────────────────
        [HttpGet]
        public IActionResult EditDeal(int id)
        {
            if (!IsCompany()) return DenyAccess();
            var deal = _db.GetDealByID(id);
            if (deal == null || deal.CompanyID != CompanyID) return DenyAccess();
            return View(new EditDealViewModel
            {
                DealID = deal.DealID,
                DealName = deal.DealName,
                Destination = deal.Destination,
                Description = deal.Description,
                BasePrice = deal.BasePrice,
                MaxCapacity = deal.MaxCapacity,
                TripDurationDays = deal.TripDurationDays,
                IsLimitedTime = deal.IsLimitedTime,
                StartDate = deal.StartDate,
                EndDate = deal.EndDate,
                EconomyMultiplier = deal.Tiers.FirstOrDefault(t => t.TierName == "Economy")?.PriceMultiplier ?? 1.00m,
                DeluxeMultiplier = deal.Tiers.FirstOrDefault(t => t.TierName == "Deluxe")?.PriceMultiplier ?? 1.30m,
                LuxuryMultiplier = deal.Tiers.FirstOrDefault(t => t.TierName == "Luxury")?.PriceMultiplier ?? 1.80m,
                EconomyBenefits = deal.Tiers.FirstOrDefault(t => t.TierName == "Economy")?.Benefits,
                DeluxeBenefits = deal.Tiers.FirstOrDefault(t => t.TierName == "Deluxe")?.Benefits,
                LuxuryBenefits = deal.Tiers.FirstOrDefault(t => t.TierName == "Luxury")?.Benefits,
            });
        }

        [HttpPost]
        public IActionResult EditDeal(EditDealViewModel vm)
        {
            if (!IsCompany()) return DenyAccess();
            if (vm.IsLimitedTime)
            {
                if (vm.StartDate < DateTime.Today)
                {
                    ViewBag.Error = "Start date cannot be in the past.";
                    return View(vm);
                }
                if (vm.EndDate <= vm.StartDate)
                {
                    ViewBag.Error = "End date must be after start date.";
                    return View(vm);
                }
            }
            bool ok = _db.UpdateDeal(vm);
            if (!ok)
            {
                ViewBag.Error = "Update failed.";
                return View(vm);
            }
            TempData["Success"] = "Deal updated successfully!";
            return RedirectToAction("Dashboard");
        }

        // ── DELETE DEAL ──────────────────────────────────────────────────────
        [HttpPost]
        public IActionResult DeleteDeal(int id)
        {
            if (!IsCompany()) return DenyAccess();
            _db.SoftDeleteDeal(id, CompanyID);
            TempData["Success"] = "Deal removed from your listings.";
            return RedirectToAction("Dashboard");
        }
    }
}