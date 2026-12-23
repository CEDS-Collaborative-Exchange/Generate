using generate.core.Config;
using generate.core.Interfaces.Helpers;
using generate.core.Interfaces.Repositories.App;
using generate.core.Interfaces.Repositories.RDS;
using generate.core.Interfaces.Services;
using generate.infrastructure.Services;
using generate.infrastructure.Services.Metadata;
using Hangfire;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using System;
using System.Threading;

namespace generate.infrastructure.Helpers
{
    public class HangfireHelper : IHangfireHelper
    {
        public void CancelMigration(string dataMigrationTypeCode)
        {
            BackgroundJob.Enqueue<IAppRepository>(x =>
                x.CompleteMigration(dataMigrationTypeCode, "error")
            );            
        }

        public void TriggerOdsTestData()
        {

            BackgroundJob.Enqueue<IMigrationService>(x =>
                    x.CreateOdsTestData(JobCancellationToken.Null)
                );
        }

        public string TriggerStagingTestData(int? schoolYear)
        {
            return BackgroundJob.Enqueue<IMigrationService>(x =>
                    x.CreateStagingTestData(JobCancellationToken.Null, schoolYear)
                );
        }

        public void TriggerSqlBasedMigration(string dataMigrationTypeCode, string parentJobId)
        {
            // SQL Based Migration - State ODS migration and legacy RDS/Report migration
            if(string.IsNullOrEmpty(parentJobId))
            {
                BackgroundJob.Enqueue<IAppRepository>(x =>
                    x.ExecuteSqlBasedMigration(dataMigrationTypeCode, JobCancellationToken.Null)
                );
            }
            else
            {
                BackgroundJob.ContinueJobWith<IAppRepository>(parentJobId, x =>
                    x.ExecuteSqlBasedMigration(dataMigrationTypeCode, JobCancellationToken.Null)
                );
            }
        }

        public void TriggerReportMigrationByYearLevelAndCategorySet(string reportCode, string reportYear, string reportLevel, string categorySetCode)
        {
            var migrationJobId = BackgroundJob.Enqueue<IFactReportRepository>(x =>
                x.ExecuteReportMigrationByYearLevelAndCategorySet(reportCode, reportYear, reportLevel, categorySetCode, null, null)
               );

            BackgroundJob.ContinueJobWith<IAppRepository>(migrationJobId, x => x.MarkReportAsComplete(reportCode));

        }

        public void TriggerRdsMigrationByYear(string taskName, string reportYear)
        {
            switch (taskName)
            {
                case "StudentCount - Submission":
                    BackgroundJob.Enqueue<IFactStudentCountRepository>(x =>
                        x.Migrate_FactStudentCounts(reportYear, "submission")
                       );

                    break;

                case "StudentCount - CTE":
                    BackgroundJob.Enqueue<IFactStudentCountRepository>(x =>
                        x.Migrate_FactStudentCounts(reportYear, "cte")
                       );

                    break;


                default:
                    break;
            }

        }

        public void TriggerSiteUpdate(string sourcePath, string appFolderName, string legacyDestinationPath = null)
        {
            BackgroundJob.Enqueue<IAppUpdateService>(x =>
                x.ExecuteSiteUpdate(sourcePath, appFolderName, legacyDestinationPath)
            );
        }

        public void TriggerMetadataUpdate(string requestedSchoolYear)
        {
            BackgroundJob.Enqueue<MetadataUpdateJob>(x =>
                x.Run(requestedSchoolYear, CancellationToken.None)
            );
        }
    }
}
