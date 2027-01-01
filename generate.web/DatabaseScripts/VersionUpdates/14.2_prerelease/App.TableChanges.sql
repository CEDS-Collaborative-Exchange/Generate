--add a notes column for elements that need detailed status explanations
--(guarded so the script can be re-run against a database that already has the column)
    if col_length('App.EtlMetadata', 'Notes') is null
    begin
        alter table app.EtlMetadata add Notes nvarchar(max) null;
    end

--update app.EtlMetadata to reflect the new staging schema changes
    update e
    set e.destination_staging_column_name = s.newcolumnname
    from app.EtlMetadata e
    inner join app.StagingSchemaChange s
    on s.oldtablename = e.destination_staging_table_name
    and s.oldcolumnname = e.destination_staging_column_name
    where e.destination_staging_column_name = s.oldcolumnname
    and s.NewGenerateVersion = '13.2'
    and s.ChangeType = 'RenameColumn'

    update e
    set e.destination_staging_column_name = s.newcolumnname
    from app.EtlMetadata e
    inner join app.StagingSchemaChange s
    on s.oldtablename = e.destination_staging_table_name
    and s.oldcolumnname = e.destination_staging_column_name
    where e.destination_staging_column_name = s.oldcolumnname
    and s.NewGenerateVersion = '14.0'
    and s.ChangeType = 'RenameColumn'

--update the dimension table name for the Part C changes
    update App.DimensionTables
    set DimensionTableName = 'DimIdeaPartBStatuses'
    where DimensionTableName = 'DimIdeaStatuses'
