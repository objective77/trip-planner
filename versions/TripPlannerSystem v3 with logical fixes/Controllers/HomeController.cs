using Microsoft.AspNetCore.Mvc;

namespace TripPlannerSystem.Controllers
{
    public class HomeController : Controller
    {
        public IActionResult Index()
        {
            return View();
        }

        public IActionResult Error() => View();
    }
}