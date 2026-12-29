using generate.core.Interfaces.Services;
using Hangfire;
using System;
using System.Threading;
using System.Threading.Tasks;

namespace generate.infrastructure.Services.Metadata
{
    /// <summary>
    /// The Hangfire job that runs a metadata update in generate.background.
    /// </summary>
    public class MetadataUpdateJob
    {
        /// <summary>How long a second update waits for the running one before it gives up.</summary>
        public const int LockTimeoutSeconds = 30 * 60;

        private readonly IFSMetadataUpdateService _metadataUpdateService;

        public MetadataUpdateJob(IFSMetadataUpdateService metadataUpdateService)
        {
            _metadataUpdateService = metadataUpdateService ?? throw new ArgumentNullException(nameof(metadataUpdateService));
        }

        /// <summary>
        /// Runs the update. Updates run one at a time: a second one waits for the first, then
        /// usually finds the year already loaded and changes nothing. The outcome is recorded by
        /// the service under the "Metadata" configuration keys; Hangfire passes its shutdown token
        /// as <paramref name="cancellationToken"/>.
        /// </summary>
        [DisableConcurrentExecution(LockTimeoutSeconds)]
        [JobDisplayName("Metadata update {0}")]
        public Task Run(string requestedSchoolYear, CancellationToken cancellationToken) =>
            _metadataUpdateService.UpdateMetadataAsync(requestedSchoolYear, cancellationToken);
    }
}
