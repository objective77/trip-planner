using Microsoft.AspNetCore.Mvc;
using TripPlannerSystem.Helpers;
using TripPlannerSystem.Models;
using TripPlannerSystem.Services;

namespace TripPlannerSystem.Controllers
{
    public class TravelerController : Controller
    {
        private readonly DatabaseService _db;
        public TravelerController(DatabaseService db) { _db = db; }

        private bool IsTraveler() => SessionHelper.IsRole(HttpContext.Session, "Traveler");
        private IActionResult DenyAccess() => RedirectToAction("Login", "Auth");
        private int UserID => HttpContext.Session.GetInt32(SessionHelper.UserID) ?? 0;

        public IActionResult Dashboard()
        {
            if (!IsTraveler()) return DenyAccess();
            ViewBag.Username = HttpContext.Session.GetString(SessionHelper.Username);
            return View();
        }

        // ── BROWSE DEALS ─────────────────────────────────────────────────────
        public IActionResult BrowseDeals(string? destination, decimal? maxBudget)
        {
            if (!IsTraveler()) return DenyAccess();
            var deals = _db.SearchDeals(destination, maxBudget);
            ViewBag.MaxPrice = _db.GetMaxDealPrice();
            ViewBag.Destination = destination ?? "";
            ViewBag.MaxBudget = maxBudget;
            return View(deals);
        }

        // ── BOOKING FORM ─────────────────────────────────────────────────────
        [HttpGet]
        public IActionResult Book(int dealID)
        {
            if (!IsTraveler()) return DenyAccess();

            var deal = _db.GetDealByID(dealID);

            if (deal == null)
            {
                TempData["Error"] = $"Deal {dealID} not found in database.";
                return RedirectToAction("BrowseDeals");
            }

            if (!deal.IsActive)
            {
                TempData["Error"] = $"Deal {dealID} exists but IsActive = false.";
                return RedirectToAction("BrowseDeals");
            }

            var traveler = _db.GetTravelerByID(UserID);
            return View(new BookingFormViewModel
            {
                DealID = deal.DealID,
                DealName = deal.DealName,
                Destination = deal.Destination,
                CompanyName = deal.CompanyName,
                BasePrice = deal.BasePrice,
                TripDurationDays = deal.TripDurationDays,
                Tiers = deal.Tiers,
                BookingStartDate = DateTime.Today,
                DietaryPreferences = traveler?.DietaryPreferences
            });
        }

        // ── BOOKING PREVIEW ──────────────────────────────────────────────────
        [HttpPost]
        public IActionResult BookPreview(BookingFormViewModel vm)
        {
            if (!IsTraveler()) return DenyAccess();
            var deal = _db.GetDealByID(vm.DealID);
            if (deal == null) return RedirectToAction("BrowseDeals");

            // Validate start date not in past
            if (vm.BookingStartDate < DateTime.Today)
            {
                ViewBag.Error = "Booking start date cannot be in the past.";
                vm.Tiers = deal.Tiers;
                vm.TripDurationDays = deal.TripDurationDays;
                return View("Book", vm);
            }

            // Calculate end date
            DateTime bookingEndDate = vm.BookingStartDate.AddDays(deal.TripDurationDays);

            // Check for overlap with existing bookings
            if (_db.HasBookingOverlap(UserID, vm.BookingStartDate, bookingEndDate))
            {
                ViewBag.Error = $"You already have a trip booked between " +
                    $"{vm.BookingStartDate:dd MMM yyyy} and {bookingEndDate:dd MMM yyyy}. " +
                    $"Please choose a different start date.";
                vm.Tiers = deal.Tiers;
                vm.TripDurationDays = deal.TripDurationDays;
                return View("Book", vm);
            }

            var tier = deal.Tiers.FirstOrDefault(t => t.TierID == vm.SelectedTierID);
            if (tier == null || vm.SelectedTierID == 0)
            {
                ViewBag.Error = "Please select a tier (Economy, Deluxe, or Luxury) before continuing.";
                vm.Tiers = deal.Tiers;
                vm.TripDurationDays = deal.TripDurationDays;
                vm.BasePrice = deal.BasePrice;
                vm.DealName = deal.DealName;
                vm.Destination = deal.Destination;
                vm.CompanyName = deal.CompanyName;
                return View("Book", vm);
            }

            return View("BookConfirm", new BookingConfirmationViewModel
            {
                DealID = vm.DealID,
                TierID = vm.SelectedTierID,
                DealName = deal.DealName,
                Destination = deal.Destination,
                CompanyName = deal.CompanyName,
                BasePrice = deal.BasePrice,
                TierName = tier.TierName,
                TierMultiplier = tier.PriceMultiplier,
                NumberOfPeople = vm.NumberOfPeople,
                RelationshipType = vm.RelationshipType,
                DietaryPreferences = vm.DietaryPreferences,
                TripDurationDays = deal.TripDurationDays,
                BookingStartDate = vm.BookingStartDate,
                BookingEndDate = bookingEndDate
            });
        }

        // ── CONFIRM BOOKING ──────────────────────────────────────────────────
        [HttpPost]
        public IActionResult ConfirmBooking(BookingConfirmationViewModel vm)
        {
            if (!IsTraveler()) return DenyAccess();
            decimal finalPrice = vm.BasePrice * vm.TierMultiplier * vm.NumberOfPeople;
            var (success, message) = _db.BookTrip(
                UserID, vm.DealID, vm.TierID,
                vm.NumberOfPeople, vm.RelationshipType,
                finalPrice, vm.BookingStartDate, vm.BookingEndDate);

            if (!success)
            {
                TempData["Error"] = message;
                return RedirectToAction("BrowseDeals");
            }

            TempData["Success"] = "Booking confirmed! Your trip is booked.";
            return View("BookSuccess", vm);
        }

        // ── PAST BOOKINGS ────────────────────────────────────────────────────
        public IActionResult PastBookings()
        {
            if (!IsTraveler()) return DenyAccess();
            var past = _db.GetPastDeals(UserID);
            return View(past);
        }
    }
}