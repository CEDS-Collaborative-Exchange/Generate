/** A site backup left in an Updates\Backups folder by a previous update. */
export interface UpdateBackup {
    fileName: string;
    lastModified: string;
}

/** The backups on the web and background servers. */
export interface UpdateBackups {
    backups: UpdateBackup[];
    /** True when applying an update overwrites these backups (legacy file-copy updates only). */
    overwrittenOnUpdate: boolean;
}
