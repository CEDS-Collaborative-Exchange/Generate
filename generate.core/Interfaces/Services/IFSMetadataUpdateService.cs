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

        /// <summary>The current submission year and the two before it, as a JSON array.</summary>
        string GetLatestSYs();
    }
}
