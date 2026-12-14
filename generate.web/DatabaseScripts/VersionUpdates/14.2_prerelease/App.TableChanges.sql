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

---------------------------------------------------------
--updates to etlMetadata for the CIID files 
---------------------------------------------------------
--incorrectly identified Discipline row in the Exiting file spec
	delete from app.etlmetadata where EtlMetadataId = 17

--updating the staging column names for 144
	update app.etlmetadata
	set Destination_Staging_Column_Name = 'SchoolIdentifierSea'
		, Destination_RDS_Dimension_Column_Name = ''
	where EtlMetadataId = 214

	update app.etlmetadata
	set Destination_Staging_Column_Name = 'StudentIdentifierState'
	where EtlMetadataId = 291

	update app.etlmetadata
	set Destination_Staging_Column_Name = 'SchoolYear'
	where EtlMetadataId = 345

--correcting the data length for 'SchoolYear'
	update app.etlmetadata
	set Destination_Staging_Column_DataLength = '4'
	where Destination_Staging_Column_Name = 'SchoolYear'

--add missing columns for 009
    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS009' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'009'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end 

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS009' 
            and Destination_Staging_Table_Name = 'PersonStatus'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'009'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'PersonStatus'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end 

--add the missing rows for 005
    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS005' 
            and Destination_Staging_Table_Name = 'K12Enrollment'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin

        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'005'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12Enrollment'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS005' 
            and Destination_Staging_Table_Name = 'K12PersonRace'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'005'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12PersonRace'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS005' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'005'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS005' 
            and Destination_Staging_Table_Name = 'Discipline'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'005'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'Discipline'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS005' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'005'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS005' 
            and Destination_Staging_Table_Name = 'PersonStatus'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'005'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'PersonStatus'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

--add the missing rows for 006
    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS006' 
            and Destination_Staging_Table_Name = 'K12Enrollment'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'006'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12Enrollment'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS006' 
            and Destination_Staging_Table_Name = 'K12PersonRace'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'006'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12PersonRace'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS006' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'006'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS006' 
            and Destination_Staging_Table_Name = 'Discipline'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin

        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'006'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'Discipline'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS006' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin

        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'006'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS006' 
            and Destination_Staging_Table_Name = 'PersonStatus'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'006'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'PersonStatus'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

--add the missing rows for 007
    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS007' 
            and Destination_Staging_Table_Name = 'K12Enrollment'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'007'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12Enrollment'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS007' 
            and Destination_Staging_Table_Name = 'K12PersonRace'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'007'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12PersonRace'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS007' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'007'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS007' 
            and Destination_Staging_Table_Name = 'Discipline'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'007'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'Discipline'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS007' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'007'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS007' 
            and Destination_Staging_Table_Name = 'PersonStatus'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'007'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'PersonStatus'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

--add the missing rows for 088
    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS088' 
            and Destination_Staging_Table_Name = 'K12Enrollment'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'088'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12Enrollment'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS088' 
            and Destination_Staging_Table_Name = 'K12PersonRace'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'088'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12PersonRace'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS088' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'088'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS088' 
            and Destination_Staging_Table_Name = 'Discipline'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'088'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'Discipline'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS088' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'088'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS088' 
            and Destination_Staging_Table_Name = 'PersonStatus'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'088'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'PersonStatus'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

--add the missing rows for 143
    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS143' 
            and Destination_Staging_Table_Name = 'K12Enrollment'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'143'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12Enrollment'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS143' 
            and Destination_Staging_Table_Name = 'K12PersonRace'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'143'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12PersonRace'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS143' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'143'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS143' 
            and Destination_Staging_Table_Name = 'Discipline'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'143'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'Discipline'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS143' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'143'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS143' 
            and Destination_Staging_Table_Name = 'PersonStatus'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'143'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'PersonStatus'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

--add the missing rows for 002
    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS002' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'002'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS002' 
            and Destination_Staging_Table_Name = 'PersonStatus'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'002'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'PersonStatus'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS002' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'LeaIdentifierSeaAccountability') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'002'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'LeaIdentifierSeaAccountability'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS002' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'SchoolIdentifierSea') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'002'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolIdentifierSea'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS002' 
            and Destination_Staging_Table_Name = 'K12Enrollment'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'002'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

--add the missing rows for 089
    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS089' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'089'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS089' 
            and Destination_Staging_Table_Name = 'PersonStatus'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'089'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'PersonStatus'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS089' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'LeaIdentifierSeaAccountability') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'089'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'LeaIdentifierSeaAccountability'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS089' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'SchoolIdentifierSea') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'089'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolIdentifierSea'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS089' 
            and Destination_Staging_Table_Name = 'IdeaDisabilityType'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'089'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'IdeaDisabilityType'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end 

--add the missing rows for 144
    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS144' 
            and Destination_Staging_Table_Name = 'K12Enrollment'
            and Destination_Staging_Column_Name = 'LeaIdentifierSeaAccountability') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'144'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12Enrollment'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'LeaIdentifierSeaAccountability'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS144' 
            and Destination_Staging_Table_Name = 'K12Enrollment'
            and Destination_Staging_Column_Name = 'SchoolIdentifierSea') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'144'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12Enrollment'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolIdentifierSea'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS144' 
            and Destination_Staging_Table_Name = 'K12Enrollment'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'144'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'K12Enrollment'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS144' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'LeaIdentifierSeaAccountability') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'144'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'LeaIdentifierSeaAccountability'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS144' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolIdentifierSea') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'144'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolIdentifierSea'
    end

    if (select count(*)
        from app.EtlMetadata 
        where EDFacts_File_Spec_Number = 'FS144' 
            and Destination_Staging_Table_Name = 'ProgramParticipationSpecialEducation'
            and Destination_Staging_Column_Name = 'SchoolYear') < 1
    begin
        insert into [App].[EtlMetadata] (
            [PresentationSortOrder],[CrossFileCombinationId],[EDFacts_File_Spec_Number],[CEDS_Path],[CEDS_Element_Name],[CEDS_Element_Definition]
            ,[CEDS_Data_Type],[CEDS_Data_Length],[CEDS_Option_Set_Code],[CEDS_Option_Set_Description],[CEDS_Element_Global_ID],[CEDS_Element_Data_Model_ID]
            ,[Destination_Staging_Table_Name],[Destination_Staging_Column_Name],[Destination_Staging_Column_DataType],[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name],[Destination_RDS_Dimension_Column_Name],[Destination_RDS_Fact_Table_Name],[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name],[Destination_RDS_Report_Column_Name]
        )
        select 
            [PresentationSortOrder]
            ,[CrossFileCombinationId]
            ,'144'--[EDFacts_File_Spec_Number]
            ,[CEDS_Path]
            ,[CEDS_Element_Name]
            ,[CEDS_Element_Definition]
            ,[CEDS_Data_Type]
            ,[CEDS_Data_Length]
            ,[CEDS_Option_Set_Code]
            ,[CEDS_Option_Set_Description]
            ,[CEDS_Element_Global_ID]
            ,[CEDS_Element_Data_Model_ID]
            ,'ProgramParticipationSpecialEducation'--[Destination_Staging_Table_Name]
            ,[Destination_Staging_Column_Name]
            ,[Destination_Staging_Column_DataType]
            ,[Destination_Staging_Column_DataLength]
            ,[Destination_RDS_Dimension_Table_Name]
            ,[Destination_RDS_Dimension_Column_Name]
            ,[Destination_RDS_Fact_Table_Name]
            ,[Destination_RDS_Fact_Column_Name]
            ,[Destination_RDS_Report_Table_Name]
            ,[Destination_RDS_Report_Column_Name]
        from [App].[EtlMetadata]
        where EDFacts_File_Spec_Number = 'FS002'
        and Destination_Staging_Table_Name = 'K12Enrollment'
        and Destination_Staging_Column_Name = 'SchoolYear'
    end