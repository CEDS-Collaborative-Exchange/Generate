using System;
using generate.core.Interfaces.Helpers;
using generate.core.Interfaces.Services;
using Microsoft.AspNetCore.Mvc;

namespace generate.background.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class MetadataUpdateController : ControllerBase
    {
        private readonly IFSMetadataUpdateService _metadataUpdateService;
        private readonly IHangfireHelper _hangfireHelper;

        public MetadataUpdateController(IFSMetadataUpdateService metadataUpdateService, IHangfireHelper hangfireHelper)
        {
            _metadataUpdateService = metadataUpdateService ?? throw new ArgumentNullException(nameof(metadataUpdateService));
            _hangfireHelper = hangfireHelper ?? throw new ArgumentNullException(nameof(hangfireHelper));
        }

        /// <summary>
        /// Queues a metadata update for the submission year and returns at once. The outcome is
        /// recorded under the "Metadata" configuration keys, which the Metadata page polls.
        /// </summary>
        [HttpPost("{schoolYear}")]
        public IActionResult Start(string schoolYear)
        {
            // Recorded before the job is queued, so the job's own status always comes after it.
            _metadataUpdateService.MarkQueued();
            _hangfireHelper.TriggerMetadataUpdate(schoolYear);
            return Accepted();
        }
    }
}
