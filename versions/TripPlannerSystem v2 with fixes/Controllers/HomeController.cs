using Microsoft.AspNetCore.Mvc;
using TripPlannerSystem.Helpers;

namespace TripPlannerSystem.Controllers
{
    public class HomeController : Controller
    {
        public IActionResult Index()
        {
            if (SessionHelper.IsLoggedIn(HttpContext.Session))
            {
                var role = HttpContext.Session.GetString(SessionHelper.UserRole);
                return role switch
                {
                    "Admin" => RedirectToAction("Dashboard", "Admin"),
                    "Company" => RedirectToAction("Dashboard", "Company"),
                    "Traveler" => RedirectToAction("Dashboard", "Traveler"),
                    _ => View()
                };
            }
            return View();
        }

        public IActionResult Error() => View();
    }
}