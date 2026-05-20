namespace TripPlannerSystem.Services
{
    public class DealExpiryService : BackgroundService
    {
        private readonly IServiceProvider _services;
        private readonly ILogger<DealExpiryService> _logger;

        public DealExpiryService(IServiceProvider services, ILogger<DealExpiryService> logger)
        {
            _services = services;
            _logger = logger;
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            while (!stoppingToken.IsCancellationRequested)
            {
                try
                {
                    var db = _services.GetRequiredService<DatabaseService>();
                    db.RunAutoExpiry();
                    _logger.LogInformation("Auto-expiry ran at {time}", DateTimeOffset.Now);
                }
                catch (Exception ex)
                {
                    _logger.LogError(ex, "Auto-expiry failed");
                }
                await Task.Delay(TimeSpan.FromHours(24), stoppingToken);
            }
        }
    }
}