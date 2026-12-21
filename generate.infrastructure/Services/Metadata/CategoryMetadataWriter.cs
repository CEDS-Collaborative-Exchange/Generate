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
    /// Writes a data set's category metadata to the App tables: the category sets of each file
    /// specification at each organization level, the categories they use and their options. Also
    /// creates the reports, table types and categories the metadata names but the tables lack.
    /// </summary>
    internal sealed class CategoryMetadataWriter
    {
        // OrganizationLevelId of the seeded levels.
        private const int SeaLevel = 1;
        private const int LeaLevel = 2;
        private const int SchoolLevel = 3;
        private const int CaoLevel = 1112;
        private const int CmoLevel = 1182;

        // File specs whose report goes to the charter levels when it has no category sets.
        private const string CaoFileSpec = "190";
        private const string CmoFileSpec = "196";

        // The DEAbbr of a file spec's "total of the education unit" data element.
        private const string TotalDataElement = "EUT";

        private readonly AppDbContext _db;

        private Dictionary<string, GenerateReport> _reportsByCode;
        private List<TableType> _tableTypes;
        private int _maxEdFactsTableTypeId;
        private Dictionary<string, Category> _categoriesByCode;
        private Category _categoryWithoutCode;

        public CategoryMetadataWriter(AppDbContext db)
        {
            _db = db ?? throw new ArgumentNullException(nameof(db));
        }

        /// <summary>
        /// Deletes the category sets, with their category links and options, of the data set's file
        /// specs for the submission year. Categories themselves are kept, since other years use them.
        /// </summary>
        public void DeleteCategorySets(IReadOnlyCollection<DataSetYearVersionDetailsByAllAbbrv> details, string submissionYear)
        {
            var fileSpecs = details.Select(d => d.FileSpecNum).Distinct().ToList();

            // Reports are matched on their code with every "c" removed (so "c002" is file spec 002),
            // as REPLACE does under the database's case-insensitive collation.
            var reportIds = _db.GenerateReports
                .Where(r => fileSpecs.Contains(r.ReportCode.Replace("c", "")))
                .Select(r => r.GenerateReportId)
                .ToList();

            var categorySetIds = _db.CategorySets
                .Where(cs => cs.SubmissionYear == submissionYear && reportIds.Contains(cs.GenerateReportId))
                .Select(cs => cs.CategorySetId)
                .ToList();

            if (categorySetIds.Count == 0)
            {
                return;
            }

            _db.CategoryOptions.Where(o => o.CategorySetId != null && categorySetIds.Contains(o.CategorySetId.Value)).ExecuteDelete();
            _db.CategorySet_Categories.Where(x => categorySetIds.Contains(x.CategorySetId)).ExecuteDelete();
            _db.CategorySets.Where(cs => categorySetIds.Contains(cs.CategorySetId)).ExecuteDelete();
        }

        /// <summary>
        /// Writes the data set's category sets, category links and options.
        /// </summary>
        /// <returns>The categories that had to be created, as name and code.</returns>
        public Dictionary<string, string> Write(IReadOnlyCollection<DataSetYearVersionDetailsByAllAbbrv> details)
        {
            LoadLookups();

            var newCategories = new Dictionary<string, string>();
            WriteDataElementCategorySets(details.Where(d => d.CSA != null).ToList(), newCategories);
            WriteFileSpecsWithoutCategorySets(details.Where(d => d.CSA == null).ToList());

            _db.SaveChanges();
            return newCategories;
        }

        private void LoadLookups()
        {
            // Lowest id first, so a code found more than once resolves to the row a database query ordered by id returns.
            _reportsByCode = new Dictionary<string, GenerateReport>(SqlTextComparer.Instance);
            foreach (var report in _db.GenerateReports.OrderBy(r => r.GenerateReportId).ToList())
            {
                if (report.ReportCode != null)
                {
                    _reportsByCode.TryAdd(report.ReportCode, report);
                }
            }

            _tableTypes = _db.TableTypes.OrderBy(t => t.TableTypeId).ToList();
            _maxEdFactsTableTypeId = _tableTypes.Count == 0 ? 0 : _tableTypes.Max(t => t.EdFactsTableTypeId);

            _categoriesByCode = new Dictionary<string, Category>(SqlTextComparer.Instance);
            _categoryWithoutCode = null;
            foreach (var category in _db.Categories.OrderBy(c => c.CategoryId).ToList())
            {
                if (category.CategoryCode == null)
                {
                    _categoryWithoutCode ??= category;
                }
                else
                {
                    _categoriesByCode.TryAdd(category.CategoryCode, category);
                }
            }
        }

        /// <summary>
        /// File specs with category sets: each data element is a category set (or the total, or a
        /// subtotal), created at every level the file spec collects, with its categories and their options.
        /// </summary>
        private void WriteDataElementCategorySets(List<DataSetYearVersionDetailsByAllAbbrv> rows, Dictionary<string, string> newCategories)
        {
            var orderedRows = rows
                .OrderBy(d => d.FileSpecNum).ThenBy(d => d.DGEDID).ThenBy(d => d.DEOrderNum).ThenBy(d => d.CategoryOrderNum)
                .ToList();

            var dataElements = orderedRows
                .Select(d => new
                {
                    d.FileSpecNum,
                    d.FileSpecName,
                    d.ElectronicFileDesc,
                    d.DEName,
                    d.DEAbbr,
                    d.DEOrderNum,
                    d.YearAbbrv,
                    d.YearValue,
                    d.TableName,
                    d.DGName,
                    d.IsDatacollEnabledLEA,
                    d.IsDatacollEnabledSCH,
                    d.IsDatacollEnabledSEA
                })
                .Distinct()
                .ToList();

            var setsByDataElement = new Dictionary<(string FileSpec, string DataElement), List<CategorySet>>();
            foreach (var element in dataElements)
            {
                var (code, name) = CategorySetCodeAndName(element.DEAbbr);
                var report = GetOrCreateReport(element.FileSpecNum, element.FileSpecName, element.ElectronicFileDesc);
                var tableType = GetOrCreateTableType(element.TableName, element.DGName);

                var levels = Levels(element.IsDatacollEnabledSEA, element.IsDatacollEnabledLEA, element.IsDatacollEnabledSCH);
                var sets = AddCategorySets(levels, report, tableType, code, name, element.DEOrderNum, SubmissionYear(element.YearAbbrv));

                var key = (element.FileSpecNum, element.DEName);
                if (!setsByDataElement.TryGetValue(key, out var list))
                {
                    setsByDataElement[key] = list = new List<CategorySet>();
                }
                list.AddRange(sets);
            }

            var categoriesByName = new Dictionary<string, Category>();
            foreach (var entry in orderedRows.Where(d => d.CategoryName is not null).Select(d => new { d.CategoryAbbr, d.CategoryName }).Distinct())
            {
                Category category = FindCategory(entry.CategoryAbbr);
                if (category == null && entry.CategoryAbbr is not null)
                {
                    category = new Category { CategoryName = entry.CategoryName, CategoryCode = entry.CategoryAbbr, EdFactsCategoryId = 0 };
                    _db.Categories.Add(category);
                    _categoriesByCode[entry.CategoryAbbr] = category;
                    newCategories.TryAdd(entry.CategoryName, entry.CategoryAbbr);
                }

                if (category != null && !categoriesByName.TryAdd(entry.CategoryName, category))
                {
                    throw new InvalidDataException($"The metadata gives the category \"{entry.CategoryName}\" more than one code.");
                }
            }

            // A category's options are those listed for it anywhere in the data set.
            var optionsByCategoryName = rows
                .Select(d => new { d.CategoryName, d.PVName, d.PVAbbr, d.PVBusinessAbbr, d.PVDescription, d.PVDisplayorder })
                .Distinct()
                .Where(o => o.CategoryName is not null)
                .ToLookup(o => o.CategoryName);

            var links = orderedRows
                .Where(d => d.CategoryName is not null)
                .Select(d => new { d.FileSpecNum, d.DEName, d.CategoryName })
                .Distinct();

            foreach (var link in links)
            {
                if (!categoriesByName.TryGetValue(link.CategoryName, out var category)
                    || !setsByDataElement.TryGetValue((link.FileSpecNum, link.DEName), out var sets))
                {
                    continue;
                }

                foreach (var set in sets)
                {
                    _db.CategorySet_Categories.Add(new CategorySet_Category { CategorySet = set, Category = category });

                    foreach (var option in optionsByCategoryName[link.CategoryName])
                    {
                        _db.CategoryOptions.Add(new CategoryOption
                        {
                            Category = category,
                            CategorySet = set,
                            CategoryOptionCode = option.PVBusinessAbbr,
                            CategoryOptionName = option.PVName,
                            CategoryOptionSequence = option.PVDisplayorder
                        });
                    }
                }
            }
        }

        /// <summary>
        /// File specs without category sets get a single "Category Set A". Those whose metadata has a
        /// total of the education unit get that too, as "TOT".
        /// </summary>
        private void WriteFileSpecsWithoutCategorySets(List<DataSetYearVersionDetailsByAllAbbrv> rows)
        {
            var fileSpecsWithTotal = rows
                .Where(d => d.DEAbbr == TotalDataElement)
                .Select(d => d.FileSpecNum)
                .ToHashSet();

            var plainFileSpecs = rows
                .Where(d => !fileSpecsWithTotal.Contains(d.FileSpecNum))
                .Select(d => new { d.FileSpecName, d.FileSpecNum, d.YearAbbrv, d.YearValue, d.IsDatacollEnabledLEA, d.IsDatacollEnabledSCH, d.IsDatacollEnabledSEA, d.ElectronicFileDesc })
                .Distinct()
                .ToList();

            foreach (var spec in plainFileSpecs)
            {
                var report = GetOrCreateReport(spec.FileSpecNum, spec.FileSpecName, spec.ElectronicFileDesc);
                AddCategorySets(CharterAwareLevels(spec.FileSpecNum, spec.IsDatacollEnabledSEA, spec.IsDatacollEnabledLEA, spec.IsDatacollEnabledSCH),
                    report, null, "CSA", "Category Set A", null, SubmissionYear(spec.YearAbbrv));
            }

            var fileSpecsWithTotalRows = rows
                .Where(d => fileSpecsWithTotal.Contains(d.FileSpecNum))
                .Select(d => new { IsTotal = d.DEAbbr == TotalDataElement, d.FileSpecName, d.FileSpecNum, d.YearAbbrv, d.YearValue, d.IsDatacollEnabledLEA, d.IsDatacollEnabledSCH, d.IsDatacollEnabledSEA, d.TableName, d.DGName, d.ElectronicFileDesc })
                .Distinct()
                .ToList();

            // Category Set A first, then the totals, as the sets were always written in that order.
            foreach (var spec in fileSpecsWithTotalRows.Where(s => !s.IsTotal).Concat(fileSpecsWithTotalRows.Where(s => s.IsTotal)))
            {
                var report = GetOrCreateReport(spec.FileSpecNum, spec.FileSpecName, spec.ElectronicFileDesc);

                // The table type is created for Category Set A too, but only the total is linked to it.
                var tableType = GetOrCreateTableType(spec.TableName, spec.DGName);

                var levels = CharterAwareLevels(spec.FileSpecNum, spec.IsDatacollEnabledSEA, spec.IsDatacollEnabledLEA, spec.IsDatacollEnabledSCH);
                if (spec.IsTotal)
                {
                    AddCategorySets(levels, report, tableType, "TOT", "Total of the Education Unit", null, SubmissionYear(spec.YearAbbrv));
                }
                else
                {
                    AddCategorySets(levels, report, null, "CSA", "Category Set A", null, SubmissionYear(spec.YearAbbrv));
                }
            }
        }

        private List<CategorySet> AddCategorySets(IEnumerable<int> organizationLevelIds, GenerateReport report, TableType tableType, string code, string name, int? sequence, string submissionYear)
        {
            var sets = new List<CategorySet>();
            foreach (int levelId in organizationLevelIds)
            {
                var set = new CategorySet
                {
                    CategorySetCode = code,
                    CategorySetName = name,
                    CategorySetSequence = sequence,
                    OrganizationLevelId = levelId,
                    SubmissionYear = submissionYear,
                    GenerateReport = report,
                    TableType = tableType
                };
                _db.CategorySets.Add(set);
                sets.Add(set);
            }
            return sets;
        }

        private static IEnumerable<int> Levels(int? sea, int? lea, int? school)
        {
            if (sea == 1) yield return SeaLevel;
            if (lea == 1) yield return LeaLevel;
            if (school == 1) yield return SchoolLevel;
        }

        private static IEnumerable<int> CharterAwareLevels(string fileSpec, int? sea, int? lea, int? school) => fileSpec switch
        {
            CaoFileSpec => new[] { CaoLevel },
            CmoFileSpec => new[] { CmoLevel },
            _ => Levels(sea, lea, school)
        };

        /// <summary>"EUT" is the total, a number is a subtotal, anything else a category set.</summary>
        private static (string Code, string Name) CategorySetCodeAndName(string dataElementAbbr)
        {
            if (dataElementAbbr == TotalDataElement)
            {
                return ("TOT", "Total of the Education Unit");
            }
            if (int.TryParse(dataElementAbbr, out int subtotal))
            {
                return ("ST" + subtotal, "Subtotal " + subtotal);
            }
            return ("CS" + dataElementAbbr, "Category Set " + dataElementAbbr);
        }

        /// <summary>"2026" from "2025-2026".</summary>
        private static string SubmissionYear(string yearAbbrv) => yearAbbrv.Split('-')[1];

        private GenerateReport GetOrCreateReport(string fileSpec, string fileSpecName, string electronicFileDesc)
        {
            if (fileSpec != null && _reportsByCode.TryGetValue(fileSpec, out var report))
            {
                return report;
            }

            report = new GenerateReport
            {
                GenerateReportControlTypeId = 2,
                GenerateReportTypeId = 3,
                IsActive = true,
                ReportCode = fileSpec,
                ReportName = string.Concat(fileSpec, ": ", fileSpecName),
                ReportShortName = fileSpec,
                ReportTypeAbbreviation = electronicFileDesc,
                ShowCategorySetControl = true,
                ShowData = true,
                ShowFilterControl = false,
                ShowGraph = false,
                ShowSubFilterControl = false,
                IsLocked = false,
                UseLegacyReportMigration = true
            };
            _db.GenerateReports.Add(report);
            if (fileSpec != null)
            {
                _reportsByCode[fileSpec] = report;
            }
            return report;
        }

        /// <summary>
        /// The table type with this exact abbreviation, created if missing. The metadata does not give an
        /// EDFacts id, so a new one takes the next number after the highest in use.
        /// </summary>
        private TableType GetOrCreateTableType(string abbreviation, string name)
        {
            var tableType = _tableTypes.FirstOrDefault(t => t.TableTypeAbbrv == abbreviation);
            if (tableType != null)
            {
                return tableType;
            }

            tableType = new TableType
            {
                TableTypeAbbrv = abbreviation,
                TableTypeName = name,
                EdFactsTableTypeId = ++_maxEdFactsTableTypeId
            };
            _db.TableTypes.Add(tableType);
            _tableTypes.Add(tableType);
            return tableType;
        }

        private Category FindCategory(string code) =>
            code == null ? _categoryWithoutCode : _categoriesByCode.GetValueOrDefault(code);
    }
}
