using System;
using System.Collections.Generic;

namespace generate.infrastructure.Services.Metadata
{
    /// <summary>
    /// Compares text the way the App tables' SQL_Latin1_General_CP1_CI_AS columns do in an EF Core
    /// equality query: ignoring case and trailing spaces, with null equal only to null.
    /// The metadata update matches codes in memory with this so it finds the rows a database query would.
    /// </summary>
    internal sealed class SqlTextComparer : IEqualityComparer<string>
    {
        public static readonly SqlTextComparer Instance = new SqlTextComparer();

        public bool Equals(string x, string y)
        {
            if (x is null || y is null)
            {
                return x is null && y is null;
            }
            return string.Equals(x.TrimEnd(' '), y.TrimEnd(' '), StringComparison.OrdinalIgnoreCase);
        }

        public int GetHashCode(string text) =>
            text is null ? 0 : StringComparer.OrdinalIgnoreCase.GetHashCode(text.TrimEnd(' '));
    }
}
