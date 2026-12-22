using generate.core.Dtos.App;
using generate.core.Interfaces.Repositories.App;
using generate.core.Interfaces.Services;
using generate.core.Models.App;
using generate.infrastructure.Contexts;
using generate.infrastructure.Services.Metadata;
using Microsoft.Extensions.Logging;
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;

namespace generate.infrastructure.Services
{
    /// <summary>
    /// Loads the EDFacts file specification metadata (category sets, categories, options and file
    /// layouts) for the ESS and Charter data sets into the App tables.
    /// </summary>
    public class MetadataUpdateService : IFSMetadataUpdateService
    {
        private const string EssDataSet = "ESS";
        private const string CharterDataSet = "CHRTR";

        private const string ConfigurationCategory = "Metadata";
        private const string EssKey = "ESSMetadata";
        private const string CharterKey = "CHRTRMetadata";
        private const string SplitKey = "||";
        private const string LastRunLogKey = "MetaLastRunLog";
        private const string StatusKey = "metaStatus";
        private const string StatusOk = "OK";
        private const string StatusFailed = "FAILED";
        private const string StatusProcessing = "PROCESSING";
        private const string MigrationStatusProcessing = "Processing";
        private const string ReportWarehouseMigration = "Report Warehouse";

        private readonly AppDbContext _appDbContext;
        private readonly IAppRepository _appRepository;
        private readonly IMetadataSource _metadataSource;
        private readonly ILogger<MetadataUpdateService> _logger;

        // Categories created during this run (name, abbreviation), reported in the status message.
        private readonly Dictionary<string, string> _newCategories = new Dictionary<string, string>();

        public MetadataUpdateService(AppDbContext appDbContext, IAppRepository appRepository, IMetadataSource metadataSource, ILogger<MetadataUpdateService> logger)
        {
            _appDbContext = appDbContext ?? throw new ArgumentNullException(nameof(appDbContext));
            _appRepository = appRepository ?? throw new ArgumentNullException(nameof(appRepository));
            _metadataSource = metadataSource ?? throw new ArgumentNullException(nameof(metadataSource));
            _logger = logger ?? throw new ArgumentNullException(nameof(logger));
        }

        public async Task<string> UpdateMetadataAsync(string requestedSchoolYear, CancellationToken cancellationToken = default)
        {
            try
            {
                if (IsReportMigrationRunning())
                {
                    // Record it, as the page shows the recorded status rather than this return value.
                    const string migrationRunning = "Data Migration is in progress. Please retry in 1 hour.";
                    SetConfiguration(LastRunLogKey, migrationRunning);
                    SetConfiguration(StatusKey, StatusFailed);
                    return migrationRunning;
                }

                SetConfiguration(LastRunLogKey, "The metadata is currently being processed.");
                SetConfiguration(StatusKey, StatusProcessing);

                bool essLoaded = await LoadDataSetAsync(EssDataSet, requestedSchoolYear, cancellationToken);
                bool charterLoaded = await LoadDataSetAsync(CharterDataSet, requestedSchoolYear, cancellationToken);

                string status;
                if (_newCategories.Count > 0)
                {
                    var logid = Guid.NewGuid().ToString();
                    _logger.LogCritical("");
                    _logger.LogCritical("Log ID: " + logid);
                    _logger.LogCritical("New Categories were inserted");
                    foreach (var item in _newCategories)
                    {
                        _logger.LogCritical("New Category Name : " + item.Key + ", Abbreviation : " + item.Value + ".");
                    }
                    _logger.LogCritical("----- END -----");
                    _logger.LogCritical("");

                    status = "The metadata was successfully updated on " + DateTime.Now.ToString() + ". New Categories were added. Please see Log ID: " + logid + ".";
                }
                else if (!essLoaded && !charterLoaded)
                {
                    status = "There were no updates made to the metadata. It was last checked on " + DateTime.Now.ToString() + " and is up to date";
                }
                else
                {
                    status = "The metadata was successfully updated on " + DateTime.Now.ToString() + ".";
                }

                SetConfiguration(LastRunLogKey, status);
                SetConfiguration(StatusKey, StatusOk);
                return status;
            }
            catch (Exception e)
            {
                var time = DateTime.Now;
                var logid = Guid.NewGuid().ToString();

                _logger.LogCritical("");
                _logger.LogCritical("Log ID: " + logid);
                _logger.LogCritical("----- Error in FS Metadata population-----");
                _logger.LogCritical("Time : " + time.ToString());
                _logger.LogCritical("Error Message : " + e.Message);
                _logger.LogCritical("InnerException : " + e.InnerException);
                _logger.LogCritical("----- END -----");
                _logger.LogCritical("");

                // Rows from the rolled-back load are still tracked; drop them so recording the failure saves only that.
                _appDbContext.ChangeTracker.Clear();

                var status = "The Metadata Update failed. The last attempt was on " + time.ToString() + ". Please see Log ID: " + logid + ". To retrieve the metadata file and manually process it, navigate to the File Storage page in GitBook at https://center-for-the-integration-of-id.gitbook.io/generate-documentation/developer-guides/installation/upgrade/generate-file-storage";

                try
                {
                    SetConfiguration(LastRunLogKey, status);
                    SetConfiguration(StatusKey, StatusFailed);
                }
                catch (Exception statusError)
                {
                    _logger.LogCritical(statusError, "Log ID: {LogId}. The failed metadata update could not be recorded.", logid);
                }

                return "FS Metadata population FAILED. Log ID: " + logid + ". Please contact your admin.";
            }
        }

        /// <summary>
        /// Loads one data set's categories and file layouts.
        /// Returns false, without changing anything, when its metadata for the school year is already loaded.
        /// </summary>
        private async Task<bool> LoadDataSetAsync(string dataSetAbbrv, string requestedSchoolYear, CancellationToken cancellationToken)
        {
            string dataSetKey = dataSetAbbrv == EssDataSet ? EssKey : CharterKey;
            List<DataSetYearVersionDetailsByAllAbbrv> details;
            int submissionYear;

            if (_metadataSource.ServesRequestedYear)
            {
                if (!int.TryParse(requestedSchoolYear, out submissionYear))
                {
                    throw new ArgumentException($"\"{requestedSchoolYear}\" is not a school year. Select a school year to load.", nameof(requestedSchoolYear));
                }
                if (IsAlreadyLoaded(dataSetKey, submissionYear.ToString())) { return false; }

                details = await _metadataSource.GetDetailsAsync(dataSetAbbrv, SchoolYearName(submissionYear), cancellationToken);
                if (details.Count == 0) { throw new InvalidDataException($"The {dataSetAbbrv} metadata package is empty."); }
            }
            else
            {
                // A package file holds one school year; its YearValue is the year the school year starts.
                details = await _metadataSource.GetDetailsAsync(dataSetAbbrv, null, cancellationToken);
                if (details.Count == 0) { throw new InvalidDataException($"The {dataSetAbbrv} metadata package is empty."); }

                submissionYear = details[0].YearValue.HasValue ? details[0].YearValue.Value + 1 : 0;
                if (IsAlreadyLoaded(dataSetKey, submissionYear.ToString())) { return false; }
            }

            int version = details[0].VersionNum ?? 0;
            string schoolYearName = SchoolYearName(submissionYear);

            // Download and check the layouts before changing anything, so a bad package leaves the tables as they were.
            List<DataSetYearVersionFSLayoutDetailsByAllAbbrv> layout = await _metadataSource.GetLayoutAsync(dataSetAbbrv, schoolYearName, cancellationToken);
            CheckLayoutYear(dataSetAbbrv, submissionYear.ToString(), layout);

            // The deletes, writes, loaded-year record and view definitions commit together, so a failure part way
            // leaves the data set's previous metadata in place. Disposing the transaction without committing rolls
            // it back. App.UpdateViewDefinitions runs on the same context and so joins this transaction.
            Dictionary<string, string> newCategories;
            await using (var transaction = await _appDbContext.Database.BeginTransactionAsync(cancellationToken))
            {
                var categoryWriter = new CategoryMetadataWriter(_appDbContext);
                categoryWriter.DeleteCategorySets(details, submissionYear.ToString());
                newCategories = categoryWriter.Write(details);

                var layoutWriter = new FileLayoutWriter(_appDbContext);
                layoutWriter.DeleteFileSubmissions(layout, submissionYear.ToString());
                layoutWriter.Write(layout, submissionYear.ToString());

                SetConfiguration(dataSetKey, submissionYear + SplitKey + version);

                _appRepository.UpdateViewDefinitions();

                await transaction.CommitAsync(cancellationToken);
            }

            // The next data set's writers load their own lookups; stop tracking this one's rows.
            _appDbContext.ChangeTracker.Clear();

            foreach (var category in newCategories)
            {
                _newCategories.TryAdd(category.Key, category.Value);
            }
            return true;
        }

        /// <summary>"2025-2026" for submission year 2026.</summary>
        private static string SchoolYearName(int submissionYear) => (submissionYear - 1).ToString() + "-" + submissionYear.ToString();

        private static void CheckLayoutYear(string dataSetAbbrv, string submissionYear, List<DataSetYearVersionFSLayoutDetailsByAllAbbrv> layout)
        {
            // YearName looks like "SY 2025-26"; the submission year is the year after the one it starts with.
            string fsLayYear = (int.Parse(layout.Select(a => a.YearName.Replace("SY ", "").Substring(0, 4)).FirstOrDefault()) + 1).ToString();
            if (fsLayYear != submissionYear)
            {
                throw new InvalidDataException($" FSLayout Year does not match FS Metadata Year for {dataSetAbbrv} DataSet. FSLayoutYear : {fsLayYear} ; FSMetaYear : {submissionYear} .");
            }
        }

        /// <summary>True when the data set's metadata for the submission year is already loaded.</summary>
        private bool IsAlreadyLoaded(string dataSetKey, string submissionYear)
        {
            // The value is "year||version"; only the year is compared.
            string loaded = GetConfiguration(dataSetKey);
            return !string.IsNullOrEmpty(loaded) && loaded.Split(SplitKey)[0] == submissionYear;
        }

        private bool IsReportMigrationRunning() =>
            _appDbContext.DataMigrations.Any(m =>
                m.DataMigrationStatus.DataMigrationStatusName == MigrationStatusProcessing
                && m.DataMigrationType.DataMigrationTypeName == ReportWarehouseMigration);

        private string GetConfiguration(string key) =>
            _appDbContext.GenerateConfigurations
                .Where(c => c.GenerateConfigurationCategory == ConfigurationCategory && c.GenerateConfigurationKey == key)
                .Select(c => c.GenerateConfigurationValue)
                .FirstOrDefault();

        private void SetConfiguration(string key, string value)
        {
            var row = _appDbContext.GenerateConfigurations
                .FirstOrDefault(c => c.GenerateConfigurationCategory == ConfigurationCategory && c.GenerateConfigurationKey == key);
            if (row == null)
            {
                _appDbContext.GenerateConfigurations.Add(new GenerateConfiguration
                {
                    GenerateConfigurationCategory = ConfigurationCategory,
                    GenerateConfigurationKey = key,
                    GenerateConfigurationValue = value
                });
            }
            else
            {
                row.GenerateConfigurationValue = value;
            }
            _appDbContext.SaveChanges();
        }

        public void MarkQueued()
        {
            SetConfiguration(LastRunLogKey, "The metadata update is queued and will start shortly.");
            SetConfiguration(StatusKey, StatusProcessing);
        }

        public bool RecoverInterruptedUpdate()
        {
            if (!string.Equals(GetConfiguration(StatusKey), StatusProcessing, StringComparison.OrdinalIgnoreCase)) { return false; }

            SetConfiguration(LastRunLogKey, "The last metadata update was interrupted before it finished on " + DateTime.Now.ToString()
                + ". No changes from it were kept. Please run the update again.");
            SetConfiguration(StatusKey, StatusFailed);
            return true;
        }

        public string GetLatestSYs()
        {
            int currentSubmissionYear = Convert.ToInt32(_appDbContext.GenerateConfigurations
                .Single(c => c.GenerateConfigurationCategory == ConfigurationCategory && c.GenerateConfigurationKey == "SchoolYear")
                .GenerateConfigurationValue);

            return "[" + currentSubmissionYear + "," + (currentSubmissionYear - 1) + "," + (currentSubmissionYear - 2) + "]";
        }
    }
}
