using generate.core.Config;
using generate.core.Interfaces.Repositories.App;
using generate.core.Interfaces.Services;
using generate.core.Models.App;
using Azure.Core;
using Azure.Identity;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using RestSharp;
using RestSharp.Authenticators;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Net;
using System.Threading;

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
        private readonly AppSettings _appSettings;
        private readonly ILogger<FSMetadataCallController> _logger;
        private readonly ManagedIdentityCredential _credential = new ManagedIdentityCredential();

        public FSMetadataCallController(
            IAppRepository appRepository,
            IFSMetadataUpdateService metadataUpdateService,
            IOptions<MetadataUpdateOptions> options,
            IOptions<AppSettings> appSettings,
            ILogger<FSMetadataCallController> logger)
        {
            _appRepository = appRepository;
            _metadataUpdateService = metadataUpdateService;
            _options = options.Value;
            _appSettings = appSettings.Value;
            _logger = logger;
        }

        /// <summary>
        /// Asks generate.background to queue a metadata update and returns 202 at once. The outcome is
        /// recorded in the "Metadata" configuration keys, which the page polls through getMetadataStatus.
        /// </summary>
        [HttpGet("fsservc/{SelSchYear}")]
        public IActionResult callfsMetaServ(string SelSchYear)
        {
            var options = new RestClientOptions(_appSettings.BackgroundUrl + "/api/MetadataUpdate/");

            // Only an Azure deployment protects background's API; see AppUpdateController.
            if (_appSettings.EnableAzureDeployment)
            {
                var token = _credential.GetToken(new TokenRequestContext(new[] { _appSettings.BackgroundApiScope }), CancellationToken.None).Token;
                options.Authenticator = new JwtAuthenticator(token);
            }

            var response = new RestClient(options).Execute(new RestRequest(Uri.EscapeDataString(SelSchYear ?? ""), Method.Post));
            if (response.StatusCode == HttpStatusCode.Accepted)
            {
                return Accepted();
            }

            _logger.LogError("Queuing the metadata update failed - Status = {StatusCode}, Error = {ErrorMessage}, Content = {Content}",
                response.StatusCode, response.ErrorMessage, response.Content);
            return StatusCode(StatusCodes.Status502BadGateway,
                "The background service could not start the metadata update (" + (response.ErrorMessage ?? response.StatusCode.ToString()) + "). Check that it is running and try again.");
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
