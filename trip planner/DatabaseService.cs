using Microsoft.Data.SqlClient;
using TripPlannerSystem.Models;

namespace TripPlannerSystem.Services
{
    // ══════════════════════════════════════════════════════════
    //   DatabaseService — ALL ADO.NET database calls live here
    //   This is the "server" layer connecting C# to SQL Server
    // ══════════════════════════════════════════════════════════
    public class DatabaseService
    {
        private readonly string _connectionString;

        public DatabaseService(IConfiguration config)
        {
            _connectionString = config.GetConnectionString("DefaultConnection")!;
        }

        private SqlConnection GetConnection() => new SqlConnection(_connectionString);

        // ──────────────────────────────────────────────────────
        // AUTH
        // ──────────────────────────────────────────────────────

        // Register new Traveler
        public bool RegisterTraveler(string username, string email, string passwordHash)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                INSERT INTO Users (Username, Email, PasswordHash, Role)
                VALUES (@u, @e, @p, 'Traveler')", conn);
            cmd.Parameters.AddWithValue("@u", username);
            cmd.Parameters.AddWithValue("@e", email);
            cmd.Parameters.AddWithValue("@p", passwordHash);
            try { cmd.ExecuteNonQuery(); return true; }
            catch { return false; }
        }

        // Register new Company
        public bool RegisterCompany(string companyName, string email, string passwordHash)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                INSERT INTO Companies (CompanyName, Email, PasswordHash)
                VALUES (@n, @e, @p)", conn);
            cmd.Parameters.AddWithValue("@n", companyName);
            cmd.Parameters.AddWithValue("@e", email);
            cmd.Parameters.AddWithValue("@p", passwordHash);
            try { cmd.ExecuteNonQuery(); return true; }
            catch { return false; }
        }

        // Login Traveler/Admin — returns AppUser or null
        public AppUser? LoginUser(string email, string role)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                SELECT UserID, Username, Email, PasswordHash, Role, BudgetLimit,
                       DietaryPreferences, IsDeleted, IsSystemDefined
                FROM Users
                WHERE Email = @e AND Role = @r AND IsDeleted = 0", conn);
            cmd.Parameters.AddWithValue("@e", email);
            cmd.Parameters.AddWithValue("@r", role);
            using var reader = cmd.ExecuteReader();
            if (!reader.Read()) return null;

            if (role == "Traveler")
                return new Traveler
                {
                    UserID = (int)reader["UserID"],
                    Username = reader["Username"].ToString()!,
                    Email = reader["Email"].ToString()!,
                    Role = reader["Role"].ToString()!,
                    BudgetLimit = reader["BudgetLimit"] == DBNull.Value ? null : (decimal?)reader["BudgetLimit"],
                    DietaryPreferences = reader["DietaryPreferences"] == DBNull.Value ? null : reader["DietaryPreferences"].ToString(),
                    IsDeleted = (bool)reader["IsDeleted"],
                    IsSystemDefined = (bool)reader["IsSystemDefined"]
                };
            else
                return new Admin
                {
                    UserID = (int)reader["UserID"],
                    Username = reader["Username"].ToString()!,
                    Email = reader["Email"].ToString()!,
                    Role = reader["Role"].ToString()!,
                    IsDeleted = (bool)reader["IsDeleted"],
                    IsSystemDefined = (bool)reader["IsSystemDefined"]
                };
        }

        // Get password hash for user login verification
        public string? GetUserPasswordHash(string email, string role)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(
                "SELECT PasswordHash FROM Users WHERE Email=@e AND Role=@r AND IsDeleted=0", conn);
            cmd.Parameters.AddWithValue("@e", email);
            cmd.Parameters.AddWithValue("@r", role);
            var result = cmd.ExecuteScalar();
            return result == null ? null : result.ToString();
        }

        // Login Company — returns Company or null
        public Company? LoginCompany(string email)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                SELECT CompanyID, CompanyName, Email, Description, LogoPath, IsDeleted
                FROM Companies WHERE Email=@e AND IsDeleted=0", conn);
            cmd.Parameters.AddWithValue("@e", email);
            using var reader = cmd.ExecuteReader();
            if (!reader.Read()) return null;
            return new Company
            {
                CompanyID   = (int)reader["CompanyID"],
                CompanyName = reader["CompanyName"].ToString()!,
                Email       = reader["Email"].ToString()!,
                Description = reader["Description"] == DBNull.Value ? null : reader["Description"].ToString(),
                LogoPath    = reader["LogoPath"]    == DBNull.Value ? null : reader["LogoPath"].ToString(),
                IsDeleted   = (bool)reader["IsDeleted"]
            };
        }

        public string? GetCompanyPasswordHash(string email)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(
                "SELECT PasswordHash FROM Companies WHERE Email=@e AND IsDeleted=0", conn);
            cmd.Parameters.AddWithValue("@e", email);
            var result = cmd.ExecuteScalar();
            return result == null ? null : result.ToString();
        }

        // ──────────────────────────────────────────────────────
        // ADMIN
        // ──────────────────────────────────────────────────────

        public bool AddAdmin(string username, string email, string passwordHash)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                INSERT INTO Users (Username, Email, PasswordHash, Role, IsSystemDefined)
                VALUES (@u, @e, @p, 'Admin', 0)", conn);
            cmd.Parameters.AddWithValue("@u", username);
            cmd.Parameters.AddWithValue("@e", email);
            cmd.Parameters.AddWithValue("@p", passwordHash);
            try { cmd.ExecuteNonQuery(); return true; }
            catch { return false; }
        }

        // Get system stats for admin dashboard
        public Dictionary<string, int> GetSystemStats()
        {
            using var conn = GetConnection();
            conn.Open();
            var stats = new Dictionary<string, int>();
            var queries = new Dictionary<string, string>
            {
                { "TotalTravelers",  "SELECT COUNT(*) FROM Users WHERE Role='Traveler' AND IsDeleted=0" },
                { "TotalCompanies",  "SELECT COUNT(*) FROM Companies WHERE IsDeleted=0" },
                { "TotalDeals",      "SELECT COUNT(*) FROM Deals WHERE IsDeleted=0" },
                { "TotalBookings",   "SELECT COUNT(*) FROM Bookings WHERE IsDeleted=0" },
                { "ActiveDeals",     "SELECT COUNT(*) FROM Deals WHERE IsActive=1 AND IsDeleted=0" },
                { "TotalAdmins",     "SELECT COUNT(*) FROM Users WHERE Role='Admin' AND IsDeleted=0" }
            };
            foreach (var q in queries)
            {
                var cmd = new SqlCommand(q.Value, conn);
                stats[q.Key] = (int)cmd.ExecuteScalar()!;
            }
            return stats;
        }

        // Get all users for admin
        public List<AppUser> GetAllUsers()
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                SELECT UserID, Username, Email, Role, IsDeleted, IsSystemDefined, CreatedAt
                FROM Users WHERE IsDeleted=0 ORDER BY CreatedAt DESC", conn);
            var list = new List<AppUser>();
            using var reader = cmd.ExecuteReader();
            while (reader.Read())
                list.Add(new AppUser
                {
                    UserID = (int)reader["UserID"],
                    Username = reader["Username"].ToString()!,
                    Email = reader["Email"].ToString()!,
                    Role = reader["Role"].ToString()!,
                    IsDeleted = (bool)reader["IsDeleted"],
                    IsSystemDefined = (bool)reader["IsSystemDefined"],
                    CreatedAt = (DateTime)reader["CreatedAt"]
                });
            return list;
        }

        // Get all companies for admin
        public List<Company> GetAllCompanies()
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                SELECT CompanyID, CompanyName, Email, Description, LogoPath, IsDeleted, CreatedAt
                FROM Companies WHERE IsDeleted=0 ORDER BY CreatedAt DESC", conn);
            var list = new List<Company>();
            using var reader = cmd.ExecuteReader();
            while (reader.Read())
                list.Add(new Company
                {
                    CompanyID   = (int)reader["CompanyID"],
                    CompanyName = reader["CompanyName"].ToString()!,
                    Email       = reader["Email"].ToString()!,
                    Description = reader["Description"] == DBNull.Value ? null : reader["Description"].ToString(),
                    LogoPath    = reader["LogoPath"]    == DBNull.Value ? null : reader["LogoPath"].ToString(),
                    IsDeleted   = (bool)reader["IsDeleted"],
                    CreatedAt   = (DateTime)reader["CreatedAt"]
                });
            return list;
        }

        // Soft delete user (protects root admin)
        public (bool success, string message) SoftDeleteUser(int userID)
        {
            using var conn = GetConnection();
            conn.Open();
            // Check if system-defined
            var check = new SqlCommand(
                "SELECT IsSystemDefined FROM Users WHERE UserID=@id", conn);
            check.Parameters.AddWithValue("@id", userID);
            var isSystem = check.ExecuteScalar();
            if (isSystem != null && (bool)isSystem)
                return (false, "Cannot delete the root admin account.");

            var cmd = new SqlCommand(
                "UPDATE Users SET IsDeleted=1 WHERE UserID=@id", conn);
            cmd.Parameters.AddWithValue("@id", userID);
            cmd.ExecuteNonQuery();
            return (true, "User deleted successfully.");
        }

        // Soft delete company
        public bool SoftDeleteCompany(int companyID)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(
                "UPDATE Companies SET IsDeleted=1 WHERE CompanyID=@id", conn);
            cmd.Parameters.AddWithValue("@id", companyID);
            cmd.ExecuteNonQuery();
            return true;
        }

        // ──────────────────────────────────────────────────────
        // COMPANY
        // ──────────────────────────────────────────────────────

        public Company? GetCompanyByID(int companyID)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                SELECT CompanyID, CompanyName, Email, Description, LogoPath, IsDeleted, CreatedAt
                FROM Companies WHERE CompanyID=@id AND IsDeleted=0", conn);
            cmd.Parameters.AddWithValue("@id", companyID);
            using var reader = cmd.ExecuteReader();
            if (!reader.Read()) return null;
            return new Company
            {
                CompanyID   = (int)reader["CompanyID"],
                CompanyName = reader["CompanyName"].ToString()!,
                Email       = reader["Email"].ToString()!,
                Description = reader["Description"] == DBNull.Value ? null : reader["Description"].ToString(),
                LogoPath    = reader["LogoPath"]    == DBNull.Value ? null : reader["LogoPath"].ToString(),
                IsDeleted   = (bool)reader["IsDeleted"],
                CreatedAt   = (DateTime)reader["CreatedAt"]
            };
        }

        public bool UpdateCompanyProfile(int companyID, string companyName,
            string email, string? description, string? logoPath)
        {
            using var conn = GetConnection();
            conn.Open();
            // Only update LogoPath column if a new logo was uploaded
            var sql = logoPath != null
                ? "UPDATE Companies SET CompanyName=@n, Email=@e, Description=@d, LogoPath=@lp WHERE CompanyID=@id"
                : "UPDATE Companies SET CompanyName=@n, Email=@e, Description=@d WHERE CompanyID=@id";
            var cmd = new SqlCommand(sql, conn);
            cmd.Parameters.AddWithValue("@n",  companyName);
            cmd.Parameters.AddWithValue("@e",  email);
            cmd.Parameters.AddWithValue("@d",  (object?)description ?? DBNull.Value);
            cmd.Parameters.AddWithValue("@id", companyID);
            if (logoPath != null)
                cmd.Parameters.AddWithValue("@lp", logoPath);
            try { cmd.ExecuteNonQuery(); return true; }
            catch { return false; }
        }

        // Get all deals for a company
        public List<Deal> GetDealsByCompany(int companyID)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                SELECT DealID, CompanyID, DealName, Destination, Description,
                       BasePrice, MaxCapacity, SeatsBooked, IsActive, IsDeleted,
                       StartDate, EndDate, CreatedAt
                FROM Deals WHERE CompanyID=@cid AND IsDeleted=0
                ORDER BY CreatedAt DESC", conn);
            cmd.Parameters.AddWithValue("@cid", companyID);
            var list = new List<Deal>();
            using var reader = cmd.ExecuteReader();
            while (reader.Read())
                list.Add(MapDeal(reader));
            return list;
        }

        // Create deal with tiers in a transaction
        public bool CreateDeal(int companyID, CreateDealViewModel vm)
        {
            using var conn = GetConnection();
            conn.Open();
            using var transaction = conn.BeginTransaction();
            try
            {
                // Insert deal
                var cmd = new SqlCommand(@"
                    INSERT INTO Deals (CompanyID, DealName, Destination, Description,
                        BasePrice, MaxCapacity, IsActive, StartDate, EndDate)
                    OUTPUT INSERTED.DealID
                    VALUES (@cid, @dn, @dest, @desc, @bp, @mc, 1, @sd, @ed)", conn, transaction);
                cmd.Parameters.AddWithValue("@cid",  companyID);
                cmd.Parameters.AddWithValue("@dn",   vm.DealName);
                cmd.Parameters.AddWithValue("@dest", vm.Destination);
                cmd.Parameters.AddWithValue("@desc", (object?)vm.Description ?? DBNull.Value);
                cmd.Parameters.AddWithValue("@bp",   vm.BasePrice);
                cmd.Parameters.AddWithValue("@mc",   vm.MaxCapacity);
                cmd.Parameters.AddWithValue("@sd",   vm.IsLimitedTime && vm.StartDate.HasValue ? (object)vm.StartDate.Value : DBNull.Value);
                cmd.Parameters.AddWithValue("@ed",   vm.IsLimitedTime && vm.EndDate.HasValue   ? (object)vm.EndDate.Value   : DBNull.Value);
                int dealID = (int)cmd.ExecuteScalar()!;

                // Insert 3 tiers
                var tiers = new[]
                {
                    ("Economy", vm.EconomyMultiplier),
                    ("Deluxe",  vm.DeluxeMultiplier),
                    ("Luxury",  vm.LuxuryMultiplier)
                };
                foreach (var (name, multiplier) in tiers)
                {
                    var tc = new SqlCommand(@"
                        INSERT INTO DealTiers (DealID, TierName, PriceMultiplier, IsActive)
                        VALUES (@did, @tn, @pm, 1)", conn, transaction);
                    tc.Parameters.AddWithValue("@did", dealID);
                    tc.Parameters.AddWithValue("@tn",  name);
                    tc.Parameters.AddWithValue("@pm",  multiplier);
                    tc.ExecuteNonQuery();
                }

                transaction.Commit();
                return true;
            }
            catch { transaction.Rollback(); return false; }
        }

        // Update deal
        public bool UpdateDeal(EditDealViewModel vm)
        {
            using var conn = GetConnection();
            conn.Open();
            using var transaction = conn.BeginTransaction();
            try
            {
                var cmd = new SqlCommand(@"
                    UPDATE Deals SET DealName=@dn, Destination=@dest, Description=@desc,
                        BasePrice=@bp, MaxCapacity=@mc, StartDate=@sd, EndDate=@ed
                    WHERE DealID=@did", conn, transaction);
                cmd.Parameters.AddWithValue("@dn",   vm.DealName);
                cmd.Parameters.AddWithValue("@dest", vm.Destination);
                cmd.Parameters.AddWithValue("@desc", (object?)vm.Description ?? DBNull.Value);
                cmd.Parameters.AddWithValue("@bp",   vm.BasePrice);
                cmd.Parameters.AddWithValue("@mc",   vm.MaxCapacity);
                cmd.Parameters.AddWithValue("@sd",   vm.IsLimitedTime && vm.StartDate.HasValue ? (object)vm.StartDate.Value : DBNull.Value);
                cmd.Parameters.AddWithValue("@ed",   vm.IsLimitedTime && vm.EndDate.HasValue   ? (object)vm.EndDate.Value   : DBNull.Value);
                cmd.Parameters.AddWithValue("@did",  vm.DealID);
                cmd.ExecuteNonQuery();

                // Update tier multipliers
                var tierUpdates = new[]
                {
                    ("Economy", vm.EconomyMultiplier),
                    ("Deluxe",  vm.DeluxeMultiplier),
                    ("Luxury",  vm.LuxuryMultiplier)
                };
                foreach (var (name, multiplier) in tierUpdates)
                {
                    var tc = new SqlCommand(@"
                        UPDATE DealTiers SET PriceMultiplier=@pm
                        WHERE DealID=@did AND TierName=@tn", conn, transaction);
                    tc.Parameters.AddWithValue("@pm",  multiplier);
                    tc.Parameters.AddWithValue("@did", vm.DealID);
                    tc.Parameters.AddWithValue("@tn",  name);
                    tc.ExecuteNonQuery();
                }

                transaction.Commit();
                return true;
            }
            catch { transaction.Rollback(); return false; }
        }

        // Soft delete deal
        public bool SoftDeleteDeal(int dealID, int companyID)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                UPDATE Deals SET IsDeleted=1, IsActive=0
                WHERE DealID=@did AND CompanyID=@cid", conn);
            cmd.Parameters.AddWithValue("@did", dealID);
            cmd.Parameters.AddWithValue("@cid", companyID);
            cmd.ExecuteNonQuery();
            return true;
        }

        // ──────────────────────────────────────────────────────
        // TRAVELER — DEALS & SEARCH
        // ──────────────────────────────────────────────────────

        // Get active deals with optional filters
        public List<Deal> SearchDeals(string? destination, decimal? maxBudget)
        {
            using var conn = GetConnection();
            conn.Open();
            var sql = @"
                SELECT d.DealID, d.CompanyID, c.CompanyName, d.DealName, d.Destination,
                       d.Description, d.BasePrice, d.MaxCapacity, d.SeatsBooked,
                       d.IsActive, d.IsDeleted, d.StartDate, d.EndDate, d.CreatedAt
                FROM Deals d
                INNER JOIN Companies c ON d.CompanyID = c.CompanyID
                WHERE d.IsActive=1 AND d.IsDeleted=0 AND c.IsDeleted=0";

            if (!string.IsNullOrWhiteSpace(destination))
                sql += " AND d.Destination LIKE @dest";
            if (maxBudget.HasValue)
                sql += " AND d.BasePrice <= @budget";

            sql += " ORDER BY d.BasePrice ASC";

            var cmd = new SqlCommand(sql, conn);
            if (!string.IsNullOrWhiteSpace(destination))
                cmd.Parameters.AddWithValue("@dest", $"%{destination}%");
            if (maxBudget.HasValue)
                cmd.Parameters.AddWithValue("@budget", maxBudget.Value);

            var list = new List<Deal>();
            using var reader = cmd.ExecuteReader();
            while (reader.Read())
                list.Add(MapDeal(reader));
            return list;
        }

        // Get max base price (for slider upper bound)
        public decimal GetMaxDealPrice()
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(
                "SELECT ISNULL(MAX(BasePrice), 100000) FROM Deals WHERE IsActive=1 AND IsDeleted=0", conn);
            return (decimal)cmd.ExecuteScalar()!;
        }

        // Get deal by ID with tiers
        public Deal? GetDealByID(int dealID)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                SELECT d.DealID, d.CompanyID, c.CompanyName, d.DealName, d.Destination,
                       d.Description, d.BasePrice, d.MaxCapacity, d.SeatsBooked,
                       d.IsActive, d.IsDeleted, d.StartDate, d.EndDate, d.CreatedAt
                FROM Deals d
                INNER JOIN Companies c ON d.CompanyID = c.CompanyID
                WHERE d.DealID=@id AND d.IsDeleted=0", conn);
            cmd.Parameters.AddWithValue("@id", dealID);
            using var reader = cmd.ExecuteReader();
            if (!reader.Read()) return null;
            var deal = MapDeal(reader);
            reader.Close();

            // Load tiers
            var tc = new SqlCommand(@"
                SELECT TierID, DealID, TierName, PriceMultiplier, IsActive
                FROM DealTiers WHERE DealID=@id AND IsActive=1", conn);
            tc.Parameters.AddWithValue("@id", dealID);
            using var tr = tc.ExecuteReader();
            while (tr.Read())
                deal.Tiers.Add(new DealTier
                {
                    TierID = (int)tr["TierID"],
                    DealID = (int)tr["DealID"],
                    TierName = tr["TierName"].ToString()!,
                    PriceMultiplier = (decimal)tr["PriceMultiplier"],
                    IsActive = (bool)tr["IsActive"]
                });
            return deal;
        }

        // Get traveler by ID (for dietary prefill)
        public Traveler? GetTravelerByID(int userID)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                SELECT UserID, Username, Email, BudgetLimit, DietaryPreferences
                FROM Users WHERE UserID=@id AND IsDeleted=0", conn);
            cmd.Parameters.AddWithValue("@id", userID);
            using var reader = cmd.ExecuteReader();
            if (!reader.Read()) return null;
            return new Traveler
            {
                UserID = (int)reader["UserID"],
                Username = reader["Username"].ToString()!,
                Email = reader["Email"].ToString()!,
                BudgetLimit = reader["BudgetLimit"] == DBNull.Value ? null : (decimal?)reader["BudgetLimit"],
                DietaryPreferences = reader["DietaryPreferences"] == DBNull.Value ? null : reader["DietaryPreferences"].ToString()
            };
        }

        // ──────────────────────────────────────────────────────
        // BOOKING — calls sp_BookTrip stored procedure
        // ──────────────────────────────────────────────────────
        public (bool success, string message) BookTrip(
            int userID, int dealID, int tierID,
            int numberOfPeople, string relationshipType,
            decimal finalPrice)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand("sp_BookTrip", conn)
            {
                CommandType = System.Data.CommandType.StoredProcedure
            };
            cmd.Parameters.AddWithValue("@UserID",           userID);
            cmd.Parameters.AddWithValue("@DealID",           dealID);
            cmd.Parameters.AddWithValue("@TierID",           tierID);
            cmd.Parameters.AddWithValue("@NumberOfPeople",   numberOfPeople);
            cmd.Parameters.AddWithValue("@RelationshipType", relationshipType);
            cmd.Parameters.AddWithValue("@FinalPrice",       finalPrice);
            try
            {
                cmd.ExecuteNonQuery();
                return (true, "Booking confirmed successfully!");
            }
            catch (SqlException ex)
            {
                // Capacity guard trigger raises error 50000 or 16
                return (false, ex.Message.Contains("capacity")
                    ? "Sorry, this deal has reached maximum capacity."
                    : "Booking failed. Please try again.");
            }
        }

        // Get past deals for traveler
        public List<PastDeal> GetPastDeals(int userID)
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand(@"
                SELECT PastDealID, SnapshotDealName, SnapshotDestination,
                       SnapshotBasePrice, SnapshotTierName, SnapshotDate
                FROM PastDeals
                WHERE UserID=@uid
                ORDER BY SnapshotDate DESC", conn);
            cmd.Parameters.AddWithValue("@uid", userID);
            var list = new List<PastDeal>();
            using var reader = cmd.ExecuteReader();
            while (reader.Read())
                list.Add(new PastDeal
                {
                    PastDealID = (int)reader["PastDealID"],
                    SnapshotDealName = reader["SnapshotDealName"].ToString()!,
                    SnapshotDestination = reader["SnapshotDestination"].ToString()!,
                    SnapshotBasePrice = (decimal)reader["SnapshotBasePrice"],
                    SnapshotTierName = reader["SnapshotTierName"].ToString()!,
                    SnapshotDate = (DateTime)reader["SnapshotDate"]
                });
            return list;
        }

        // ──────────────────────────────────────────────────────
        // AUTO EXPIRY
        // ──────────────────────────────────────────────────────
        public void RunAutoExpiry()
        {
            using var conn = GetConnection();
            conn.Open();
            var cmd = new SqlCommand("sp_AutoExpireDeals", conn)
            {
                CommandType = System.Data.CommandType.StoredProcedure
            };
            cmd.ExecuteNonQuery();
        }

        // ──────────────────────────────────────────────────────
        // HELPER — map SqlDataReader row → Deal object
        // ──────────────────────────────────────────────────────
        private Deal MapDeal(SqlDataReader r) => new Deal
        {
            DealID      = (int)r["DealID"],
            CompanyID   = (int)r["CompanyID"],
            CompanyName = r["CompanyName"] == DBNull.Value ? "" : r["CompanyName"].ToString()!,
            DealName    = r["DealName"].ToString()!,
            Destination = r["Destination"].ToString()!,
            Description = r["Description"] == DBNull.Value ? null : r["Description"].ToString(),
            BasePrice   = (decimal)r["BasePrice"],
            MaxCapacity = (int)r["MaxCapacity"],
            SeatsBooked = (int)r["SeatsBooked"],
            IsActive    = (bool)r["IsActive"],
            IsDeleted   = (bool)r["IsDeleted"],
            StartDate   = r["StartDate"] == DBNull.Value ? null : (DateTime?)r["StartDate"],
            EndDate     = r["EndDate"]   == DBNull.Value ? null : (DateTime?)r["EndDate"],
            CreatedAt   = (DateTime)r["CreatedAt"]
        };
    }
}
