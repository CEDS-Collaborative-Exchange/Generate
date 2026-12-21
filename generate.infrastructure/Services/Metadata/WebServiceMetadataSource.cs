using generate.core.Config;
using generate.core.Dtos.App;
using generate.core.Interfaces.Services;
using Microsoft.Extensions.Options;
using Newtonsoft.Json.Linq;
using System;
using System.Collections.Generic;
using System.IO;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

namespace generate.infrastructure.Services.Metadata
{
    /// <summary>
    /// Downloads the metadata from the metadata web service. Each request returns a link,
    /// and the package itself is downloaded from that link.
    /// </summary>
    public sealed class WebServiceMetadataSource : IMetadataSource
    {
        private const string CollectionAbbrv = "EDFACTS";
        private const string DetailsEndpoint = "DataSetYearVersionDetailsByAllAbbrvExt";
        private const string LayoutEndpoint = "DataSetYearVersionFSLayoutDetailsByAllAbbrvExt";

        private readonly HttpClient _httpClient;
        private readonly MetadataUpdateOptions _options;

        public WebServiceMetadataSource(HttpClient httpClient, IOptions<MetadataUpdateOptions> options)
        {
            _httpClient = httpClient ?? throw new ArgumentNullException(nameof(httpClient));
            _options = options?.Value ?? throw new ArgumentNullException(nameof(options));
        }

        public bool ServesRequestedYear => true;

        public Task<List<DataSetYearVersionDetailsByAllAbbrv>> GetDetailsAsync(string dataSetAbbrv, string schoolYearName, CancellationToken cancellationToken = default)
            => DownloadAsync<DataSetYearVersionDetailsByAllAbbrv>(DetailsEndpoint, MetadataJson.DetailsProperty, dataSetAbbrv, schoolYearName, cancellationToken);

        public Task<List<DataSetYearVersionFSLayoutDetailsByAllAbbrv>> GetLayoutAsync(string dataSetAbbrv, string schoolYearName, CancellationToken cancellationToken = default)
            => DownloadAsync<DataSetYearVersionFSLayoutDetailsByAllAbbrv>(LayoutEndpoint, MetadataJson.LayoutProperty, dataSetAbbrv, schoolYearName, cancellationToken);

        private async Task<List<T>> DownloadAsync<T>(string endpoint, string wrapperProperty, string dataSetAbbrv, string schoolYearName, CancellationToken cancellationToken)
        {
            string description = $"{dataSetAbbrv} {schoolYearName} metadata from {endpoint}";
            string requestUrl = _options.WebServiceUrl + endpoint
                + "?collectionAbbrv=" + Uri.EscapeDataString(CollectionAbbrv)
                + "&dataSetAbbrv=" + Uri.EscapeDataString(dataSetAbbrv)
                + "&yearAbbrv=" + Uri.EscapeDataString(schoolYearName);

            string downloadUrl;
            using (var response = await _httpClient.GetAsync(requestUrl, cancellationToken))
            {
                EnsureSuccess(response, description);
                string body = await response.Content.ReadAsStringAsync(cancellationToken);
                downloadUrl = JObject.Parse(body).Value<string>("downloadUrl");
            }

            if (string.IsNullOrWhiteSpace(downloadUrl))
            {
                throw new InvalidDataException($"The metadata web service returned no download link for the {description}.");
            }

            using var download = await _httpClient.GetAsync(downloadUrl, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
            EnsureSuccess(download, description + " (package download)");
            await using var stream = await download.Content.ReadAsStreamAsync(cancellationToken);
            using var text = new StreamReader(stream);
            return MetadataJson.ReadList<T>(text, wrapperProperty, description);
        }

        private static void EnsureSuccess(HttpResponseMessage response, string description)
        {
            if (!response.IsSuccessStatusCode)
            {
                throw new HttpRequestException(
                    $"The metadata web service returned {(int)response.StatusCode} ({response.ReasonPhrase}) for the {description}.",
                    null,
                    response.StatusCode);
            }
        }
    }
}
