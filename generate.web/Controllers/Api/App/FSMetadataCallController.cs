using generate.core.Config;
using generate.core.Interfaces.Repositories.App;
using generate.core.Interfaces.Services;
using generate.core.Models.App;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;

namespace generate.web.Controllers.Api.App
{
    [Route("api/app/fsmetadata")]
    [ResponseCache(Duration = 0)]
    [ApiController]
    [Authorize]
    public class FSMetadataCallController : Controller
    {
        private readonly IAppRepository _appRepository;
        private readonly IFSMetadataUpdateService _metadataUpdateService;
        private readonly MetadataUpdateOptions _options;

        public FSMetadataCallController(
            IAppRepository appRepository,
            IFSMetadataUpdateService metadataUpdateService,
            IOptions<MetadataUpdateOptions> options)
        {
            _appRepository = appRepository;
            _metadataUpdateService = metadataUpdateService;
            _options = options.Value;
        }

        [HttpGet("fsservc/{SelSchYear}")]
        public async Task<IActionResult> callfsMetaServ(string SelSchYear)
        {
            // The outcome is recorded in the "Metadata" configuration keys, which the page polls through getMetadataStatus.
            await _metadataUpdateService.UpdateMetadataAsync(SelSchYear);
            return Ok();
        }

        [HttpGet("getMetadataStatus")]
        public JsonResult getMetadataStatus()
        {
            List<GenerateConfiguration> metadataConfig = _appRepository.GetAll<GenerateConfiguration>(0, 0).Where(t => t.GenerateConfigurationCategory == "Metadata").ToList();
            return Json(metadataConfig);
        }

        [HttpGet("getlatestSYs")]
        public string getlatestSYs()
        {
            return _metadataUpdateService.GetLatestSYs();
        }

        /// <summary>"True" when the metadata is read from package files rather than the web service.</summary>
        [HttpGet("getMetaUplFlag")]
        public string getMetaUplFlag()
        {
            return "\"" + (!_options.UseWebService).ToString() + "\"";
        }
    }
}
