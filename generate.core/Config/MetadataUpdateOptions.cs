using Microsoft.Extensions.Configuration;

namespace generate.core.Config
{
    /// <summary>
    /// Settings for the EDFacts file specification metadata update, bound from the <c>AppSettings</c>
    /// section. The configuration key names are the ones existing installations already use.
    /// </summary>
    public class MetadataUpdateOptions
    {
        /// <summary>
        /// True to download the metadata from the web service at <see cref="WebServiceUrl"/>;
        /// false to read the package files from <see cref="FileLocation"/>.
        /// </summary>
        [ConfigurationKeyName("useWSforFSMetaUpd")]
        public bool UseWebService { get; set; }

        /// <summary>Base URL of the metadata web service, ending in a slash.</summary>
        [ConfigurationKeyName("fsWSURL")]
        public string WebServiceUrl { get; set; }

        /// <summary>Folder holding the package files when <see cref="UseWebService"/> is false.</summary>
        [ConfigurationKeyName("fsMetaFileLoc")]
        public string FileLocation { get; set; }

        [ConfigurationKeyName("fsMetaESSDetailFileName")]
        public string EssDetailFileName { get; set; }

        [ConfigurationKeyName("fsMetaESSLayoutFileName")]
        public string EssLayoutFileName { get; set; }

        [ConfigurationKeyName("fsMetaCHRDetailFileName")]
        public string CharterDetailFileName { get; set; }

        [ConfigurationKeyName("fsMetaCHRLayoutFileName")]
        public string CharterLayoutFileName { get; set; }
    }
}
