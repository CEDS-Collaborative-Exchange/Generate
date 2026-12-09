using System;
using System.Linq;
using System.Collections.Generic;
using generate.infrastructure.Contexts;
using generate.core.Models.App;
using Microsoft.EntityFrameworkCore;
using System.Data;
using System.Threading.Tasks;
using generate.core.Interfaces.Repositories.App;
using generate.core.Interfaces.Repositories.RDS;
using System.Threading;
using Hangfire;


namespace generate.infrastructure.Repositories.App
{

    public class AppRepository : RepositoryBase, IAppRepository, IDisposable
    {
        private CancellationTokenSource source;
        private readonly IRDSRepository _rdsRepository;
        public AppRepository(AppDbContext context, IRDSRepository rdsRepository)
            : base(context)
        {
            this.source = new CancellationTokenSource();
            _rdsRepository = rdsRepository;
        }

        public void Dispose()
        {
            source?.Cancel();
            source?.Dispose();
            source = null;
            GC.SuppressFinalize(this);
        }
        
        public void StartMigration(string dataMigrationTypeCode, bool setToProcessing = false)
        {
            // Start time (UTC date)
            DateTime startDate = DateTime.UtcNow;

            // Get dataMigration for type
            DataMigration dataMigration = Find<DataMigration>(m => m.DataMigrationType.DataMigrationTypeCode == dataMigrationTypeCode, 0, 0, d => d.DataMigrationStatus).FirstOrDefault();

            // Get statuses
            List<DataMigrationStatus> dataMigrationStatuses = GetAllReadOnly<DataMigrationStatus>(0, 0).ToList();
            DataMigrationStatus pendingStatus = null;
            DataMigrationStatus processingStatus = null;

            if (dataMigrationStatuses != null)
            {
                pendingStatus = dataMigrationStatuses.FirstOrDefault(s => s.DataMigrationStatusCode == "pending");
                processingStatus = dataMigrationStatuses.FirstOrDefault(s => s.DataMigrationStatusCode == "processing");
            }

            if (dataMigration != null)
            {
                // Set Migration Status to pending, set last trigger date
                if (setToProcessing && processingStatus != null)
                {
                    dataMigration.DataMigrationStatusId = processingStatus.DataMigrationStatusId;
                }
                else if (pendingStatus != null)
                {
                    dataMigration.DataMigrationStatusId = pendingStatus.DataMigrationStatusId;
                }
                dataMigration.LastTriggerDate = startDate;
                Save();
            }

           
            LogDataMigrationHistory(dataMigrationTypeCode, dataMigrationTypeCode.ToUpper() + " Migration Started", true);

        }

        public void CompleteReportMigrationIfReady()
        {
            // Make sure all report tasks are completed

            var reportsPending = _context.Set<GenerateReport>().Any(x => x.IsLocked);
            
            if (!reportsPending)
            {
                this.CompleteMigration("report", "success");
            }

        }

        public void CompleteMigration(string dataMigrationTypeCode, string dataMigrationStatusCode)
        {
            DataMigration dataMigration = _context.Set<DataMigration>().FirstOrDefault(x => x.DataMigrationType.DataMigrationTypeCode == dataMigrationTypeCode);

            if (dataMigration == null) return;

            // Make sure we get latest from database in case data was updated by Hangfire
            _context.Entry<DataMigration>(dataMigration).Reload();

            var migrationStatus = _context.Set<DataMigrationStatus>().FirstOrDefault(x => x.DataMigrationStatusId == dataMigration.DataMigrationStatusId);
            var currentStatus = "";

            if (migrationStatus != null)
            {
                currentStatus = migrationStatus.DataMigrationStatusCode;
            }

            if (dataMigration.DataMigrationStatus != null)
            {
                currentStatus = dataMigration.DataMigrationStatus.DataMigrationStatusCode;
            }

            // Do not complete if status is already error
            if (currentStatus != "error")
            {
                // Set duration if not error/canceled
                if (dataMigrationStatusCode != "error")
                {
                    var startTime = dataMigration.LastTriggerDate;
                    var endTime = DateTime.UtcNow;
                    var duration = endTime.Subtract(startTime.Value);
                    dataMigration.LastDurationInSeconds = (int)duration.TotalSeconds;
                }

                var dataMigrationStatus = _context.Set<DataMigrationStatus>().FirstOrDefault(x => x.DataMigrationStatusCode == dataMigrationStatusCode);
                dataMigration.DataMigrationStatusId = dataMigrationStatus.DataMigrationStatusId;

                // take: 0 returns all reports; the default page size (50) misses locked reports past the first page
                var lockedReport = this.GetReports(0, 0).FirstOrDefault(r => r.IsLocked && r.GenerateReport_FactTypes.Count > 0);
                if (lockedReport != null)
                {
                    var factTypeId = lockedReport.GenerateReport_FactTypes[0].FactTypeId;
                    var dataMigrtionTasks = _context.Set<DataMigrationTask>().OrderBy(t => t.TaskSequence).Where(t => t.FactTypeId == factTypeId).Select(t => t.DataMigrationTaskId.ToString()).ToList();
                    dataMigration.DataMigrationTaskList = string.Join(",", dataMigrtionTasks);
                    _context.SaveChanges();
                }

                // Log migration complete message
                if (dataMigrationStatusCode == "error")
                {
                    LogDataMigrationHistory(dataMigrationTypeCode, dataMigrationTypeCode.ToUpper() + " Migration Complete - either due to error or cancellation", true);
                    this.MarkReportsAsComplete();
                }
                else
                {
                    LogDataMigrationHistory(dataMigrationTypeCode, dataMigrationTypeCode.ToUpper() + " Migration Complete - successful", true);
                }
            }
            else
            {
                LogDataMigrationHistory(dataMigrationTypeCode, dataMigrationTypeCode.ToUpper() + " Migration Completed after Cancel/Error", true);
                this.MarkReportsAsComplete();
            }
        }

        public void MarkReportsAsComplete()
        {
            // take: 0 returns all reports so every locked report is unlocked, not just the first 50
            var lockedReports = this.GetReports(0, 0).Where(r => r.IsLocked).ToList();
            foreach (var report in lockedReports)
            {
                this.MarkReportAsComplete(report.ReportCode);
            }
        }

        public void LogException(string dataMigrationTypeCode, Exception ex)
        {
            LogDataMigrationHistory(dataMigrationTypeCode, "Error Occurred - " + ex.Message, true);
            LogDataMigrationHistory(dataMigrationTypeCode, "Error Stack Trace = " + ex.StackTrace, true);

            if (ex.InnerException != null)
            {
                LogDataMigrationHistory(dataMigrationTypeCode, "Error Inner Exception Message = " + ex.InnerException.Message, true);
            }
        }

        public void LogDataMigrationHistory(string dataMigrationTypeCode, string dataMigrationHistoryMessage, bool logToDatabase = true)
        {

            Console.WriteLine(DateTime.Now + " - " + dataMigrationTypeCode + " - " + dataMigrationHistoryMessage);

            if (logToDatabase)
            {
                DataMigrationHistory historyRecord = new DataMigrationHistory();
                DataMigrationType dataMigrationType = Find<DataMigrationType>(s => s.DataMigrationTypeCode == dataMigrationTypeCode).FirstOrDefault();

                if (dataMigrationType != null)
                {
                    historyRecord = new DataMigrationHistory();
                    historyRecord.DataMigrationHistoryDate = DateTime.UtcNow;
                    historyRecord.DataMigrationTypeId = dataMigrationType.DataMigrationTypeId;
                    historyRecord.DataMigrationHistoryMessage = dataMigrationHistoryMessage;
                    Create(historyRecord);
                    Save();
                }

            }

        }

        public IEnumerable<DataMigrationHistory> GetMigrationHistory(string dataMigrationTypeCode, int skip = 0, int take = 1000)
        {
            DbSet<DataMigrationHistory> set = _context.Set<DataMigrationHistory>();
            IQueryable<DataMigrationHistory> results = set.AsQueryable();

            results = results.Include(r => r.DataMigrationType);

            //if (dataMigrationTypeCode != null)
            //{
            //    results = results.Where(r => r.DataMigrationType.DataMigrationTypeCode == dataMigrationTypeCode);
            //}

            results = results.OrderByDescending(r => r.DataMigrationHistoryDate);

            if (skip != 0)
            {
                results = results.Skip(skip);
            }

            if (take != 0)
            {
                results = results.Take(take);
            }

            return results;
        }

        public void ExecuteSqlBasedMigration(string dataMigrationTypeCode, IJobCancellationToken jobCancellationToken)
        {
            try
            {
                // Start migration
                StartMigration(dataMigrationTypeCode, false);

                // Run migration

                // Workaround for the fact that ShutdownCancellationToken is not called when the job is deleted
                // https://github.com/HangfireIO/Hangfire/issues/211

                //var source = new CancellationTokenSource();

                var connection = _context.Database.GetDbConnection();

                if (connection.State != ConnectionState.Open)
                {
                    connection.Open();
                }

                //if (jobCancellationToken != null)
                //{
                //    Task.Run(() =>
                //    {
                //        try
                //        {
                //            while (true)
                //            {
                //                Thread.Sleep(1000);
                //                jobCancellationToken.ThrowIfCancellationRequested();
                //            }
                //        }
                //        catch (Exception)
                //        {
                //            this.source.Cancel(); 
                //            this.source.Dispose();
                //        }
                //    }, this.source.Token);
                //}

                //var dbTask = _context.Database.ExecuteSqlRawAsync("app.Migrate_Data", this.source.Token);
                //dbTask.Wait();

                //_context.Database.SetCommandTimeout(oldTimeOut);

                using (var command = connection.CreateCommand())
                using (var watcherStop = new CancellationTokenSource())
                {
                    // Hangfire only signals deletion/shutdown through the job token, so poll it and
                    // cancel the running SQL command when it fires. The watcher is stopped as soon as
                    // the command returns, because Hangfire disposes the job token when the job ends.
                    Task watcher = Task.CompletedTask;
                    if (jobCancellationToken != null)
                    {
                        var stopToken = watcherStop.Token;
                        watcher = Task.Run(() =>
                        {
                            try
                            {
                                while (!stopToken.WaitHandle.WaitOne(1000))
                                {
                                    jobCancellationToken.ThrowIfCancellationRequested();
                                }
                            }
                            catch (OperationCanceledException)
                            {
                                // Job was deleted/aborted or the server is shutting down.
                                if (!stopToken.IsCancellationRequested)
                                {
                                    Console.Error.WriteLine($"Cancellation requested for {dataMigrationTypeCode} migration; cancelling Migrate_Data.");
                                    try { command.Cancel(); } catch (Exception cancelEx) { Console.Error.WriteLine($"Failed to cancel Migrate_Data: {cancelEx.Message}"); }
                                }
                            }
                            catch (ObjectDisposedException)
                            {
                                // Job already finished and Hangfire disposed its token — nothing to cancel.
                            }
                        });
                    }

                    try
                    {
                        command.CommandTimeout = 300000;
                        command.CommandText = "EXEC app.Migrate_Data";
                        command.ExecuteNonQuery();
                    }
                    finally
                    {
                        watcherStop.Cancel();
                        watcher.Wait();
                    }
                }
            }
            catch (Exception ex)
            {
                this.LogException(dataMigrationTypeCode, ex);
                this.CompleteMigration(dataMigrationTypeCode, "error");
                throw;
            }



        }


        public IEnumerable<GenerateReport> GetReports(string reportTypeCode, int skip = 0, int take = 50)
        {

            DbSet<GenerateReport> set = _context.Set<GenerateReport>();
            IQueryable<GenerateReport> results = set.AsQueryable();

            results = results.Include(r => r.GenerateReportControlType);
            results = results.Include(r => r.GenerateReport_FactTypes);
            results = results.Include(r => r.GenerateReport_OrganizationLevels)
                .ThenInclude((GenerateReport_OrganizationLevel p) => p.OrganizationLevel);
            results = results.Include(r => r.GenerateReportFilterOptions);
            results = results.Include(r => r.CedsConnection);
            results = results.Include(r => r.CategorySets)
                .ThenInclude((CategorySet p) => p.CategorySet_Categories)
                .ThenInclude((CategorySet_Category cs) => cs.Category);


            if (reportTypeCode != null)
            {
                results = results.Where(r => r.GenerateReportType.ReportTypeCode == reportTypeCode);
            }

            results = results.OrderBy(r => r.ReportSequence != null ? r.ReportSequence.ToString() : r.ReportShortName);

            if (skip != 0)
            {
                results = results.Skip(skip);
            }

            if (take != 0)
            {
                results = results.Take(take);
            }

            return results;
        }

        public IEnumerable<GenerateReport> GetReports(int skip = 0, int take = 50)
        {

            DbSet<GenerateReport> set = _context.Set<GenerateReport>();
            IQueryable<GenerateReport> results = set.AsQueryable();

            results = results.Include(r => r.GenerateReport_FactTypes);

            results = results.Where(r => r.IsActive);
            results = results.OrderBy(r => r.ReportCode);

            if (skip != 0)
            {
                results = results.Skip(skip);
            }

            if (take != 0)
            {
                results = results.Take(take);
            }

            return results;
        }

        public IQueryable<CategorySet> GetCategorySets(string reportCode, string reportYear, string reportLevel)
        {
            IQueryable<CategorySet> categorySets = _context.Set<CategorySet>()
            .Include(x => x.TableType)
            .Include(x => x.OrganizationLevel)
            .Where(x =>
                x.GenerateReport.ReportCode == reportCode &&
                x.SubmissionYear == reportYear                
            );
            
            if (reportLevel != null)
            {
                categorySets = categorySets.Where(x => x.OrganizationLevel.LevelCode == reportLevel);
            }

            return categorySets;
        }

        public void MarkReportAsComplete(string reportCode)
        {

            // Verify that all pending jobs have completed first

            var api = JobStorage.Current.GetMonitoringApi();
            var reportMigrationJobs = api.ProcessingJobs(0, (int)api.ProcessingCount()).Where(x => x.Value.InProcessingState && x.Value.Job.Method.Name == "ExecuteReportMigrationByYearLevelAndCategorySet");

            if (!reportMigrationJobs.Any())
            {
                GenerateReport report = _context.Set<GenerateReport>().Where(x => x.ReportCode == reportCode).FirstOrDefault();
                if (report != null)
                {
                    report.IsLocked = false;
                    _context.SaveChanges();
                }

                this.CompleteReportMigrationIfReady();

            }

        }

        public void UpdateViewDefinitions()
        {

            int? oldTimeOut = _context.Database.GetCommandTimeout();
            _context.Database.SetCommandTimeout(11000);
            _context.Database.ExecuteSqlRaw("app.UpdateViewDefinitions");
            _context.Database.SetCommandTimeout(oldTimeOut);


        }

        public void RunBeforeTests(int submissionYear)
        {

            int? oldTimeOut = _context.Database.GetCommandTimeout();
            _context.Database.SetCommandTimeout(11000);
            _context.Database.ExecuteSqlRaw("app.Run_Before_Tests @submissionYear = {0}", submissionYear);
            _context.Database.SetCommandTimeout(oldTimeOut);

        }

        public void toggleReportLock(string factTypeCode, string reportCode, bool isLocked)
        {

            if (reportCode != "")
            {
                var report = _context.Set<GenerateReport>().FirstOrDefault(x => x.ReportCode == reportCode);
                report.IsLocked = isLocked;
                _context.SaveChanges();
            }
            else if (factTypeCode != "")
            {
                var factType = _rdsRepository.GetFactType(factTypeCode);
                var reports = Find<GenerateReport>(t => t.GenerateReport_FactTypes.Any(t => t.FactTypeId == factType.DimFactTypeId)).ToList();
                foreach (var report in reports)
                {
                    report.IsLocked = isLocked;
                    _context.SaveChanges();
                }
            }
            else
            {
                var reportList = "029,002,005,006,007,009,032,033,040,052,088,089,116,118,141,143,144,175,178,179,185,188,189,194";
                string[] reportCodes = reportList.Split(',');
                var reports = Find<GenerateReport>(t =>reportCodes.Contains(t.ReportCode) &&  t.IsActive).ToList();
                foreach (var report in reports)
                {
                    report.IsLocked = isLocked;
                    _context.SaveChanges();
                }
            }

        }

        public void EnableOrDisableTests(string fileSpecNumbers, bool enable = true)
        {
            int? oldTimeOut = _context.Database.GetCommandTimeout();
            _context.Database.SetCommandTimeout(11000);
            _context.Database.ExecuteSqlRaw("app.Enable_Disable_Tests @fileSpecNumbers = {0}, @isActive = {1}", fileSpecNumbers, enable);
            _context.Database.SetCommandTimeout(oldTimeOut);
        }

        public void MigrateMetadata(string dataSetType, int submissionYear, bool isTransferAppToMetadata = true)
        {
            int? oldTimeOut = _context.Database.GetCommandTimeout();
            _context.Database.SetCommandTimeout(11000);
            _context.Database.ExecuteSqlRaw("app.Migrate_Metadata @dataSetType = {0}, @submissionYear = {1}, @isTransferAppToMetadata = {2}", dataSetType, submissionYear, isTransferAppToMetadata);
            _context.Database.SetCommandTimeout(oldTimeOut);
        }
    }
}
