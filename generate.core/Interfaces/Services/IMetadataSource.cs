using generate.core.Dtos.App;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;

namespace generate.core.Interfaces.Services
{
    /// <summary>
    /// Where the EDFacts file specification metadata comes from: the metadata web service,
    /// or package files saved on disk.
    /// </summary>
    public interface IMetadataSource
    {
        /// <summary>
        /// True when the source serves whichever school year is asked for (the web service).
        /// False when it holds a single package and the school year is read from its contents (files);
        /// such a source ignores the <c>schoolYearName</c> it is given.
        /// </summary>
        bool ServesRequestedYear { get; }

        /// <summary>
        /// The category metadata of a data set (ESS or CHRTR) for a school year such as "2025-2026".
        /// </summary>
        Task<List<DataSetYearVersionDetailsByAllAbbrv>> GetDetailsAsync(string dataSetAbbrv, string schoolYearName, CancellationToken cancellationToken = default);

        /// <summary>
        /// The file layouts of a data set (ESS or CHRTR) for a school year such as "2025-2026".
        /// </summary>
        Task<List<DataSetYearVersionFSLayoutDetailsByAllAbbrv>> GetLayoutAsync(string dataSetAbbrv, string schoolYearName, CancellationToken cancellationToken = default);
    }
}
