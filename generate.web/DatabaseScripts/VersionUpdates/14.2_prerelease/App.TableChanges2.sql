-- Insert staging schema changes for version 14.1
    IF NOT EXISTS (SELECT 1 FROM App.StagingSchemaChange WHERE NewGenerateVersion = '14.1')
    BEGIN
        INSERT App.StagingSchemaChange
            (OldGenerateVersion, NewGenerateVersion, OldTableName, NewTableName, ChangeType, OldColumnName, NewColumnName, NewDataDefinition, IsRequiredForEDFacts)
        VALUES
        ('14.0','14.1','ProgramParticipationTitleIII','ProgramParticipationTitleIII','RenameColumn','EnglishLearnerParticipation','TitleIIIEnglishLearnerParticipationStatus',NULL,1),
        ('14.0','14.1','OrganizationCustomSchoolIndicatorStatusType','OrganizationCustomSchoolIndicatorStatusType','RenameColumn','StatedDefinedIndicatorStatus','StateDefinedIndicatorStatus',NULL,0),
        ('14.0','14.1','OrganizationCustomSchoolIndicatorStatusType','OrganizationCustomSchoolIndicatorStatusType','RenameColumn','StatedDefinedCustomIndicatorStatusType','StateDefinedCustomIndicatorStatusType',NULL,0),
        ('14.0','14.1','OrganizationSchoolIndicatorStatus','OrganizationSchoolIndicatorStatus','RenameColumn','StatedDefinedIndicatorStatus','StateDefinedIndicatorStatus',NULL,0),
        ('14.0','14.1','K12Organization','K12Organization','DropColumn','School_ComprehensiveAndTargetedSupport',NULL,NULL,1),
        ('14.0','14.1','OrganizationSchoolComprehensiveAndTargetedSupport','OrganizationSchoolComprehensiveAndTargetedSupport','DropTable',NULL,NULL,NULL,1),
        ('14.0','14.1','K12Organization','K12Organization','AddColumn',NULL,'School_AdditionalTargetedSupport','VARCHAR(100) NULL',1)
    END

------------------------------------------------------------
--cleanup the structure of the app.EtlMetadata table
------------------------------------------------------------

--drop the 'fs' from the file spec column
    update app.EtlMetadata
    set edfacts_File_Spec_Number = right(edfacts_File_Spec_Number, 3)

--move longer columns to the notes column and truncate the columns before altering their data types
    if exists (select 1 from app.EtlMetadata where len(CEDS_Path) > 100)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, ' ', CEDS_Path)
            , CEDS_Path = left(CEDS_Path, 100)
        where len(CEDS_Path) > 100;
    end
    if exists (select 1 from app.EtlMetadata where len(CEDS_Element_Name) > 100)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, ' ', CEDS_Element_Name)
            , CEDS_Element_Name = left(CEDS_Element_Name, 100)
        where len(CEDS_Element_Name) > 100
    end
    if exists (select 1 from app.EtlMetadata where len(CEDS_Element_Definition) > 2000)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, ' ', CEDS_Element_Definition)
            , CEDS_Element_Definition = left(CEDS_Element_Definition, 2000)
        where len(CEDS_Element_Definition) > 2000;
    end
    if exists (select 1 from app.EtlMetadata where len(CEDS_Data_Type) > 50)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, ' ', CEDS_Data_Type)
            , CEDS_Data_Type = left(CEDS_Data_Type, 50)
        where len(CEDS_Data_Type) > 50;
    end
    if exists (select 1 from app.EtlMetadata where len(CEDS_Option_Set_Description) > 300)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, ' ', CEDS_Option_Set_Description)
            , CEDS_Option_Set_Description = left(CEDS_Option_Set_Description, 300)
        where len(CEDS_Option_Set_Description) > 300;
    end
    if exists (select 1 from app.EtlMetadata where len(CEDS_Element_Global_ID) > 20)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, CEDS_Element_Global_ID)
            , CEDS_Element_Global_ID = left(CEDS_Element_Global_ID, 20)
        where len(CEDS_Element_Global_ID) > 20;
    end
    if exists (select 1 from app.EtlMetadata where len(CEDS_Element_Data_Model_ID) > 20)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, CEDS_Element_Data_Model_ID)
            , CEDS_Element_Data_Model_ID = left(CEDS_Element_Data_Model_ID, 20)
        where len(CEDS_Element_Data_Model_ID) > 20;
    end
    if exists (select 1 from app.EtlMetadata where len(Destination_Staging_Table_Name) > 100)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, Destination_Staging_Table_Name)
            , Destination_Staging_Table_Name = left(Destination_Staging_Table_Name, 100)
        where len(Destination_Staging_Table_Name) > 100;
    end
    if exists (select 1 from app.EtlMetadata where len(Destination_Staging_Column_Name) > 100)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, Destination_Staging_Column_Name)
            , Destination_Staging_Column_Name = left(Destination_Staging_Column_Name, 100)
        where len(Destination_Staging_Column_Name) > 100;
    end
    if exists (select 1 from app.EtlMetadata where len(Destination_RDS_Dimension_Table_Name) > 100)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, Destination_RDS_Dimension_Table_Name)
            , Destination_RDS_Dimension_Table_Name = left(Destination_RDS_Dimension_Table_Name, 100)
        where len(Destination_RDS_Dimension_Table_Name) > 100;
    end
    if exists (select 1 from app.EtlMetadata where len(Destination_RDS_Dimension_Column_Name) > 250)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, Destination_RDS_Dimension_Column_Name)
            , Destination_RDS_Dimension_Column_Name = left(Destination_RDS_Dimension_Column_Name, 250)
        where len(Destination_RDS_Dimension_Column_Name) > 250;
    end
    if exists (select 1 from app.EtlMetadata where len(Destination_RDS_Fact_Table_Name) > 100)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, Destination_RDS_Fact_Table_Name)
            , Destination_RDS_Fact_Table_Name = left(Destination_RDS_Fact_Table_Name, 100)
        where len(Destination_RDS_Fact_Table_Name) > 100;
    end
    if exists (select 1 from app.EtlMetadata where len(Destination_RDS_Fact_Column_Name) > 100)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, Destination_RDS_Fact_Column_Name)
            , Destination_RDS_Fact_Column_Name = left(Destination_RDS_Fact_Column_Name, 100)
        where len(Destination_RDS_Fact_Column_Name) > 100;
    end
    if exists (select 1 from app.EtlMetadata where len(Destination_RDS_Report_Column_Name) > 100)
    begin
        update app.EtlMetadata
        set Notes = concat(Notes, Destination_RDS_Report_Column_Name)
            , Destination_RDS_Report_Column_Name = left(Destination_RDS_Report_Column_Name, 100)
        where len(Destination_RDS_Report_Column_Name) > 100;
    end

--reset the datatype so that they are all not varchar(max)
    alter table app.EtlMetadata alter column EDFacts_File_Spec_Number nvarchar(3) null;
    alter table app.EtlMetadata alter column CEDS_Path nvarchar(100) null;
    alter table app.EtlMetadata alter column CEDS_Element_Name nvarchar(100) null;
    alter table app.EtlMetadata alter column CEDS_Element_Definition nvarchar(2000) null;
    alter table app.EtlMetadata alter column CEDS_Data_Type nvarchar(50) null;
    alter table app.EtlMetadata alter column CEDS_Data_Length nvarchar(50) null;
    alter table app.EtlMetadata alter column CEDS_Option_Set_Code nvarchar(100) null;
    alter table app.EtlMetadata alter column CEDS_Option_Set_Description nvarchar(300) null;
    alter table app.EtlMetadata alter column CEDS_Element_Global_ID nvarchar(20) null;
    alter table app.EtlMetadata alter column CEDS_Element_Data_Model_ID nvarchar(20) null;
    alter table app.EtlMetadata alter column Destination_Staging_Table_Name nvarchar(100) null;
    alter table app.EtlMetadata alter column Destination_Staging_Column_Name nvarchar(100) null;
    alter table app.EtlMetadata alter column Destination_Staging_Column_DataType nvarchar(50) null;
    alter table app.EtlMetadata alter column Destination_Staging_Column_DataLength nvarchar(50) null;
    alter table app.EtlMetadata alter column Destination_RDS_Dimension_Table_Name nvarchar(100) null;
    alter table app.EtlMetadata alter column Destination_RDS_Dimension_Column_Name nvarchar(250) null;
    alter table app.EtlMetadata alter column Destination_RDS_Fact_Table_Name nvarchar(100) null;
    alter table app.EtlMetadata alter column Destination_RDS_Fact_Column_Name nvarchar(100) null;
    alter table app.EtlMetadata alter column Destination_RDS_Report_Table_Name nvarchar(100) null;
    alter table app.EtlMetadata alter column Destination_RDS_Report_Column_Name nvarchar(100) null;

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
