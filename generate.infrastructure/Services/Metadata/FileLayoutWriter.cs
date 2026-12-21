using generate.core.Dtos.App;
using generate.core.Models.App;
using generate.infrastructure.Contexts;
using Microsoft.EntityFrameworkCore;
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;

namespace generate.infrastructure.Services.Metadata
{
    /// <summary>
    /// Writes a data set's file layouts to the App tables: a file submission for each file spec at each
    /// level it is collected at, and its columns. Columns are shared between submissions and years, so
    /// an existing column with the same name, length, type and display name is reused.
    /// </summary>
    internal sealed class FileLayoutWriter
    {
        // File specs whose file submissions are described by their file type alone, without the level.
        private static readonly HashSet<string> UnprefixedFileSpecs = new HashSet<string>
        {
            "033", "129", "131", "132", "219", "221", "223", "225", "231", "232", "233", "234", "235", "236", "237", "238"
        };

        // The SEA submission of these file specs belongs to the charter levels.
        private const string CaoFileSpec = "190";
        private const string CmoFileSpec = "196";

        private const string HeaderColumnType = "HDR";
        private const int MaxDescriptionLength = 50;
        private const int MaxColumnNameLength = 50;
        private const int MaxDisplayNameLength = 100;

        private readonly AppDbContext _db;

        private Dictionary<(int Length, string Name, string DataType, string DisplayName), FileColumn> _columns;

        public FileLayoutWriter(AppDbContext db)
        {
            _db = db ?? throw new ArgumentNullException(nameof(db));
        }

        /// <summary>
        /// Deletes the file submissions of the data set's file specs for the submission year, and the
        /// columns that no other file submission uses.
        /// </summary>
        public void DeleteFileSubmissions(IReadOnlyCollection<DataSetYearVersionFSLayoutDetailsByAllAbbrv> layout, string submissionYear)
        {
            var fileSpecs = layout.Select(l => l.FileSpecNum).Distinct().ToList();

            // Reports are matched on their code with every "c" removed (so "c002" is file spec 002),
            // as REPLACE does under the database's case-insensitive collation.
            var reportIds = _db.GenerateReports
                .Where(r => fileSpecs.Contains(r.ReportCode.Replace("c", "")))
                .Select(r => r.GenerateReportId)
                .ToList();

            var submissionIds = _db.FileSubmissions
                .Where(fs => fs.SubmissionYear == submissionYear && reportIds.Contains((int)fs.GenerateReportId))
                .Select(fs => fs.FileSubmissionId)
                .ToList();

            if (submissionIds.Count == 0)
            {
                return;
            }

            var columnIds = _db.FileSubmission_FileColumns
                .Where(x => submissionIds.Contains(x.FileSubmissionId))
                .Select(x => x.FileColumnId)
                .Distinct()
                .ToList();

            // Columns used by another report's submission this year, or by any submission in another year.
            var sharedColumnIds = _db.FileSubmission_FileColumns
                .Where(x => columnIds.Contains(x.FileColumnId)
                    && ((x.FileSubmission.SubmissionYear == submissionYear && !reportIds.Contains((int)x.FileSubmission.GenerateReportId))
                        || x.FileSubmission.SubmissionYear != submissionYear))
                .Select(x => x.FileColumnId)
                .Distinct()
                .ToList();

            var unusedColumnIds = columnIds.Except(sharedColumnIds).ToList();

            _db.FileSubmission_FileColumns.Where(x => submissionIds.Contains(x.FileSubmissionId)).ExecuteDelete();
            if (unusedColumnIds.Count > 0)
            {
                _db.FileColumns.Where(c => unusedColumnIds.Contains(c.FileColumnId)).ExecuteDelete();
            }
            _db.FileSubmissions.Where(fs => submissionIds.Contains(fs.FileSubmissionId)).ExecuteDelete();
        }

        /// <summary>
        /// Writes the file submissions and their columns. The file specs' reports must exist; the
        /// category metadata creates any that are missing.
        /// </summary>
        public void Write(IReadOnlyCollection<DataSetYearVersionFSLayoutDetailsByAllAbbrv> layout, string submissionYear)
        {
            var levels = _db.OrganizationLevels.OrderBy(l => l.OrganizationLevelId).ToList();
            OrganizationLevel Level(string code) =>
                levels.FirstOrDefault(l => SqlTextComparer.Instance.Equals(l.LevelCode, code))
                ?? throw new InvalidDataException($"The organization level \"{code}\" is missing.");
            var sea = Level("SEA");
            var lea = Level("LEA");
            var school = Level("SCH");
            var cao = Level("CAO");
            var cmo = Level("CMO");

            var reportsByCode = new Dictionary<string, GenerateReport>(SqlTextComparer.Instance);
            foreach (var report in _db.GenerateReports.OrderBy(r => r.GenerateReportId).ToList())
            {
                if (report.ReportCode != null)
                {
                    reportsByCode.TryAdd(report.ReportCode, report);
                }
            }

            _columns = new Dictionary<(int, string, string, string), FileColumn>(new ColumnKeyComparer());
            foreach (var column in _db.FileColumns.OrderBy(c => c.FileColumnId).ToList())
            {
                _columns.TryAdd((column.ColumnLength, column.ColumnName, column.DataType, column.DisplayName), column);
            }

            var rowsByFileSpec = layout.ToLookup(l => l.FileSpecNum);
            foreach (string fileSpec in layout.Select(l => l.FileSpecNum).OrderBy(f => f).Distinct())
            {
                if (fileSpec == null || !reportsByCode.TryGetValue(fileSpec, out var report))
                {
                    throw new InvalidDataException($"File spec {fileSpec} has a file layout but no report.");
                }

                var rows = rowsByFileSpec[fileSpec].ToList();
                var first = rows[0];

                if (first.IsDatacollEnabledSEA == 1)
                {
                    var seaLevel = fileSpec == CaoFileSpec ? cao : fileSpec == CmoFileSpec ? cmo : sea;
                    AddSubmission(rows, "STA", seaLevel, "SEA ", report, submissionYear);
                }
                if (first.IsDatacollEnabledLEA == 1)
                {
                    AddSubmission(rows, "LEA", lea, "LEA ", report, submissionYear);
                }
                if (first.IsDatacollEnabledSCH == 1)
                {
                    AddSubmission(rows, "SCH", school, "SCHOOL ", report, submissionYear);
                }
            }

            _db.SaveChanges();
        }

        private void AddSubmission(List<DataSetYearVersionFSLayoutDetailsByAllAbbrv> rows, string educationUnitLevel, OrganizationLevel level,
            string descriptionPrefix, GenerateReport report, string submissionYear)
        {
            var first = rows[0];
            string description = UnprefixedFileSpecs.Contains(first.FileSpecNum) ? first.FileType : descriptionPrefix + first.FileType;

            var submission = new FileSubmission
            {
                OrganizationLevel = level,
                SubmissionYear = submissionYear,
                GenerateReport = report,
                FileSubmissionDescription = Truncate(description, MaxDescriptionLength),
                FileSubmission_FileColumns = new List<FileSubmission_FileColumn>()
            };
            _db.FileSubmissions.Add(submission);

            var columns = rows
                .Where(r => r.EULevelAbbr == educationUnitLevel && r.ColTypeAbbr != HeaderColumnType)
                .OrderBy(r => r.ColSeqNum);

            foreach (var row in columns)
            {
                submission.FileSubmission_FileColumns.Add(new FileSubmission_FileColumn
                {
                    FileColumn = GetOrCreateColumn(row),
                    StartPosition = (int)row.ColStartPos,
                    EndPosition = (int)row.ColEndPos,
                    SequenceNumber = (int)row.ColSeqNum,
                    IsOptional = row.ColOptionalityAbbr == "M"
                });
            }
        }

        private FileColumn GetOrCreateColumn(DataSetYearVersionFSLayoutDetailsByAllAbbrv row)
        {
            string name = Truncate(row.ColName, MaxColumnNameLength);
            if (name == "Student Count")
            {
                name = "Amount";
            }
            string dataType = row.ColDataTypeAbbr == "Decimal - 2 places" ? "Decimal2" : row.ColDataTypeAbbr;
            string displayName = string.IsNullOrEmpty(row.ColDisplayName) ? "" : row.ColDisplayName;

            var key = ((int)row.ColLen, name, dataType, displayName);
            if (_columns.TryGetValue(key, out var column))
            {
                return column;
            }

            column = new FileColumn
            {
                ColumnLength = (int)row.ColLen,
                ColumnName = name,
                DataType = dataType,
                DisplayName = Truncate(displayName, MaxDisplayNameLength)
            };
            _db.FileColumns.Add(column);
            _columns[key] = column;
            return column;
        }

        /// <summary>Text longer than the limit is cut to one character less than the limit, as it always has been.</summary>
        private static string Truncate(string text, int maxLength) =>
            text != null && text.Length > maxLength ? text.Substring(0, maxLength - 1) : text;

        private sealed class ColumnKeyComparer : IEqualityComparer<(int Length, string Name, string DataType, string DisplayName)>
        {
            public bool Equals((int Length, string Name, string DataType, string DisplayName) x, (int Length, string Name, string DataType, string DisplayName) y) =>
                x.Length == y.Length
                && SqlTextComparer.Instance.Equals(x.Name, y.Name)
                && SqlTextComparer.Instance.Equals(x.DataType, y.DataType)
                && SqlTextComparer.Instance.Equals(x.DisplayName, y.DisplayName);

            public int GetHashCode((int Length, string Name, string DataType, string DisplayName) key) =>
                HashCode.Combine(key.Length,
                    SqlTextComparer.Instance.GetHashCode(key.Name),
                    SqlTextComparer.Instance.GetHashCode(key.DataType),
                    SqlTextComparer.Instance.GetHashCode(key.DisplayName));
        }
    }
}
