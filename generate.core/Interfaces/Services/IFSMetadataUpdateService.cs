using System.Threading;
using System.Threading.Tasks;

namespace generate.core.Interfaces.Services
{
    public interface IFSMetadataUpdateService
    {
        /// <summary>
        /// Loads the ESS and Charter file specification metadata into the App tables and records
        /// the outcome under the "Metadata" configuration keys MetaLastRunLog and metaStatus.
        /// A data set is skipped when its metadata for the school year is already loaded.
        /// </summary>
        /// <param name="requestedSchoolYear">
        /// The submission year to load, such as "2026". Used only when the metadata comes from the
        /// web service; package files carry their own school year.
        /// </param>
        /// <returns>The status message that was recorded.</returns>
        Task<string> UpdateMetadataAsync(string requestedSchoolYear, CancellationToken cancellationToken = default);

        /// <summary>
        /// Records that an update has been queued, so the Metadata page shows it as processing
        /// until the background job starts and records its own progress.
        /// </summary>
        void MarkQueued();

        /// <summary>
        /// Marks an update still recorded as processing as failed. Call when no update can be
        /// running, such as at background service startup, so an update cut off part way (its
        /// changes already rolled back) does not leave the status stuck at processing.
        /// </summary>
        /// <returns>True when a processing status was replaced.</returns>
        bool RecoverInterruptedUpdate();

        /// <summary>The current submission year and the two before it, as a JSON array.</summary>
        string GetLatestSYs();
    }
}
