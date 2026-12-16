using System.Collections.Generic;

namespace generate.core.Dtos.App
{
    /// <summary>
    /// The site backups found on the web and background servers, for the settings page's
    /// warning before a download.
    /// </summary>
    public class UpdateBackupsDto
    {
        public List<UpdateBackupDto> Backups { get; set; } = new List<UpdateBackupDto>();

        // True when applying an update overwrites these backups: the legacy file-copy update
        // (AppSettings:EnableAzureDeployment = false) re-creates them under the same names. The
        // Azure deployment never makes or touches backups.
        public bool OverwrittenOnUpdate { get; set; }
    }
}
