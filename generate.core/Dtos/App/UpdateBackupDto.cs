using System;

namespace generate.core.Dtos.App
{
    /// <summary>
    /// A site backup left in an app's Updates\Backups folder by a previous legacy (file-copy)
    /// update. The next update replaces it, so the settings page warns about it before a download.
    /// </summary>
    public class UpdateBackupDto
    {
        // e.g. "generate.background_backup.zip"
        public string FileName { get; set; }
        public DateTime LastModified { get; set; }
    }
}
