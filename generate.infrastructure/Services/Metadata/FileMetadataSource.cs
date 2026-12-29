using generate.core.Config;
using generate.core.Dtos.App;
using generate.core.Interfaces.Services;
using Microsoft.Extensions.Options;
using System;
using System.Collections.Generic;
using System.IO.Abstractions;
using System.Threading;
using System.Threading.Tasks;

namespace generate.infrastructure.Services.Metadata
{
    /// <summary>
    /// Reads the metadata from package files saved in a folder, for installations that cannot
    /// reach the metadata web service. The folder holds one package (one school year) per data set.
    /// </summary>
    public sealed class FileMetadataSource : IMetadataSource
    {
        private readonly IFileSystem _fileSystem;
        private readonly MetadataUpdateOptions _options;

        public FileMetadataSource(IFileSystem fileSystem, IOptions<MetadataUpdateOptions> options)
        {
            _fileSystem = fileSystem ?? throw new ArgumentNullException(nameof(fileSystem));
            _options = options?.Value ?? throw new ArgumentNullException(nameof(options));
        }

        public bool ServesRequestedYear => false;

        public Task<List<DataSetYearVersionDetailsByAllAbbrv>> GetDetailsAsync(string dataSetAbbrv, string schoolYearName, CancellationToken cancellationToken = default)
        {
            string fileName = PickFile(dataSetAbbrv, _options.EssDetailFileName, _options.CharterDetailFileName);
            return Task.FromResult(Read<DataSetYearVersionDetailsByAllAbbrv>(fileName, MetadataJson.DetailsProperty));
        }

        public Task<List<DataSetYearVersionFSLayoutDetailsByAllAbbrv>> GetLayoutAsync(string dataSetAbbrv, string schoolYearName, CancellationToken cancellationToken = default)
        {
            string fileName = PickFile(dataSetAbbrv, _options.EssLayoutFileName, _options.CharterLayoutFileName);
            return Task.FromResult(Read<DataSetYearVersionFSLayoutDetailsByAllAbbrv>(fileName, MetadataJson.LayoutProperty));
        }

        private static string PickFile(string dataSetAbbrv, string essFileName, string charterFileName) => dataSetAbbrv switch
        {
            "ESS" => essFileName,
            "CHRTR" => charterFileName,
            _ => throw new ArgumentOutOfRangeException(nameof(dataSetAbbrv), dataSetAbbrv, "Unknown metadata data set.")
        };

        private List<T> Read<T>(string fileName, string wrapperProperty)
        {
            string path = _fileSystem.Path.Combine(_options.FileLocation ?? string.Empty, fileName ?? string.Empty);
            using var text = _fileSystem.File.OpenText(path);
            return MetadataJson.ReadList<T>(text, wrapperProperty, "metadata file " + path);
        }
    }
}
