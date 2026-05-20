namespace TripPlannerSystem.Helpers
{
    public static class SessionHelper
    {
        public const string UserID = "UserID";
        public const string UserRole = "UserRole";
        public const string Username = "Username";
        public const string CompanyID = "CompanyID";
        public const string CompanyName = "CompanyName";

        public static bool IsLoggedIn(ISession session)
            => !string.IsNullOrEmpty(session.GetString(UserRole));

        public static bool IsRole(ISession session, string role)
            => session.GetString(UserRole) == role;

        public static void SetUserSession(ISession session, int userID, string username, string role)
        {
            session.SetInt32(UserID, userID);
            session.SetString(Username, username);
            session.SetString(UserRole, role);
        }

        public static void SetCompanySession(ISession session, int companyID, string companyName)
        {
            session.SetInt32(CompanyID, companyID);
            session.SetString(CompanyName, companyName);
            session.SetString(UserRole, "Company");
        }

        public static void ClearSession(ISession session) => session.Clear();
    }
}