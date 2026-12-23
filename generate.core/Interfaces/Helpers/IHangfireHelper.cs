using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;

namespace generate.core.Interfaces.Helpers
{
    public interface IHangfireHelper
    {
        void TriggerOdsTestData();
        string TriggerStagingTestData(int? schoolYear);
        void TriggerSqlBasedMigration(string dataMigrationTypeCode, string parentJobId);
        void TriggerReportMigrationByYearLevelAndCategorySet(string reportCode, string reportYear, string reportLevel, string categorySetCode);
        void TriggerRdsMigrationByYear(string taskName, string reportYear);

        void CancelMigration(string dataMigrationTypeCode);

        void TriggerSiteUpdate(string sourcePath, string appFolderName, string legacyDestinationPath = null);

        /// <summary>Queues a metadata update for the submission year, such as "2026".</summary>
        void TriggerMetadataUpdate(string requestedSchoolYear);

    }
}
