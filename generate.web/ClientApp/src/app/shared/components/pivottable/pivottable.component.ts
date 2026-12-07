/// <reference path="../../../app.config.ts" />
import { Component, Input, Renderer2, ElementRef, SimpleChange, ViewEncapsulation, ViewChild } from '@angular/core';

import { GenerateReportDataDto } from '../../../models/app/generateReportDataDto';
import { GenerateReportParametersDto } from '../../../models/app/generateReportParametersDto';
import { CategoryOptionDto } from '../../../models/app/categoryOptionDto';
import { MatPaginator, PageEvent } from '@angular/material/paginator';
import { MatDialog } from '@angular/material/dialog';
//import ReportDebugInformationComponent

import { ReportDebugInformationComponent } from '../../reportcontrols/reportdebuginformation.component'; 

//import * as XLSX from '../../../../lib/xlsx-js-style/dist/xlsx.bundle.js'
import * as XLSX from '../../../../lib/xlsx-js-style/xlsx.js'
//import * as XLSX from '../../../../../node_modules/xlsx-js-style/dist/xlsx.bundle.js'

declare let $: any;

export let inclusions: any;
export let populateReport: any;
export let reportData: GenerateReportDataDto;
export let filterBy: any;
export let filterBy2: any;
export let gstudentCount: any;

export let studentCountColumn: any;
export let aggregateColumn: any;

//Size columns to their longest text (capped) and wrap long labels, growing rows to fit the wrapped lines.
//Rows above startRow (report captions) are left untouched.
function autoFitWorksheet(ws: any, startRow: number) {
    const minWidth = 10, maxWidth = 45, lineHeight = 15, rowPadding = 10;
    const range = XLSX.utils.decode_range(ws['!ref']);
    const merges: any[] = ws['!merges'] || [];
    const getMerge = (r, c) => merges.find(m => m.s.r === r && m.s.c === c);
    const getText = cell => (cell.w != null ? cell.w : String(cell.v ?? '')).trim();
    const getLines = (text: string, width: number) => Math.max(Math.ceil(text.length / Math.max(width - 2, 1)), 1);

    //Column widths from cells that occupy a single column
    const widths: number[] = [];
    for (let c = range.s.c; c <= range.e.c; c++) {
        let longest = 0;
        for (let r = startRow; r <= range.e.r; r++) {
            const cell = ws[XLSX.utils.encode_cell({ r: r, c: c })];
            const merge = getMerge(r, c);
            if (!cell || (merge && merge.e.c > merge.s.c))
                continue;
            longest = Math.max(longest, getText(cell).length);
        }
        widths.push(Math.min(Math.max(longest + 2, minWidth), maxWidth));
    }
    ws['!cols'] = widths.map(w => ({ wch: w }));

    //Wrap text and grow each row to fit its tallest cell
    const rows: any[] = ws['!rows'] || [];
    for (let r = startRow; r <= range.e.r; r++) {
        let lines = 1;
        for (let c = range.s.c; c <= range.e.c; c++) {
            const cell = ws[XLSX.utils.encode_cell({ r: r, c: c })];
            if (!cell)
                continue;
            cell.s = { ...cell.s, alignment: { ...(cell.s && cell.s.alignment), wrapText: true, vertical: 'center' } };

            const merge = getMerge(r, c);
            if (merge && merge.e.r > merge.s.r)
                continue; //text spreads over several rows
            const lastCol = merge ? merge.e.c : c;
            let width = 0;
            for (let mc = c; mc <= lastCol; mc++)
                width += widths[mc - range.s.c];
            lines = Math.max(lines, getLines(getText(cell), width));
        }
        const height = lines * lineHeight + rowPadding;
        rows[r] = { hpx: Math.max(height, (rows[r] && rows[r].hpx) || 0) };
    }

    //Cells spanning several rows (e.g. pivot column labels with rowspan 2) grow the last spanned row if they don't fit
    merges.filter(m => m.s.r >= startRow && m.e.r > m.s.r).forEach(m => {
        const cell = ws[XLSX.utils.encode_cell(m.s)];
        if (!cell)
            return;
        let width = 0, height = 0;
        for (let c = m.s.c; c <= m.e.c; c++)
            width += widths[c - range.s.c];
        for (let r = m.s.r; r <= m.e.r; r++)
            height += rows[r].hpx;
        const needed = getLines(getText(cell), width) * lineHeight + rowPadding;
        if (needed > height)
            rows[m.e.r].hpx += needed - height;
    });
    ws['!rows'] = rows;
}

@Component({
    selector: 'app-pivottable',
    templateUrl: './pivottable.component.html',
    styleUrls: ['./pivottable.component.scss'],
    encapsulation: ViewEncapsulation.None,
    standalone: false
})
export class PivottableComponent {

    @Input() reportDataDto: GenerateReportDataDto;
    @ViewChild(MatPaginator) paginator: MatPaginator;
    @ViewChild('container', { read: ElementRef }) searchContainer: ElementRef;


    currentPage: number = 0;
    itemsPerPage: number = 10;
    totalItems: number;
    self: any;
    constructor(private renderer: Renderer2, private dialog: MatDialog) {
       /* console.log('constructor');*/
        this.populateReport = this.populateReport.bind(this);
        this.markSearchFields = this.markSearchFields.bind(this);
        this.restoreSearchFields = this.restoreSearchFields.bind(this);
    }

    private normalizeReportValue(value: any) {
        return (value ?? '').toString().trim().toLowerCase();
    }

    openDialog(data: any) {
        this.dialog.open(ReportDebugInformationComponent, {
            width: '1000px',
            minHeight: '700px',
            maxHeight: '1200px',
            data: data
        });
    }
    closeDialog() {
        this.dialog.closeAll();
    }
    ngOnInit() {

        filterBy = {};

        filterBy2 = {};

        //studentCountColumn = "studentCount";
        //aggregateColumn = "sex";

        inclusions = {};

        gstudentCount = this.studentCount;

        reportData = JSON.parse(JSON.stringify(this.reportDataDto));

        /*console.log('ngOnInit');*/

        this.populateReport();
        //        this.paginator.firstPage();

        $('.pvtAxisLabel').find('span').remove();

        $("body").on("keyup", ".filter", function (e) {
            if (e.key === 'Enter' || e.keyCode === 13) {
                if ($(this).val() != '') {
                    inclusions[$(this).parent().text()] = $(this).val();

                    $('.pvtAxisLabel').find('input').each(function () {
                        filterBy['filterCol'] = $(this).closest('.pvtAxisLabel').text();
                        filterBy['filterValue'] = $(this).val();

                        let colKey = $(this).closest('.pvtAxisLabel').text();
                        colKey = colKey.replace('*', '');
                        filterBy2[colKey] = $(this).val();
                    });

                    this.populateReport();
                }
            }
        });

        $("body").on("click", "#btnSearch", function (e) {
            $('.pvtAxisLabel').find('input').each(function () {
                filterBy['filterCol'] = $(this).closest('.pvtAxisLabel').text();
                filterBy['filterValue'] = $(this).val();

                let colKey = $(this).closest('.pvtAxisLabel').text();
                colKey = colKey.replace('*', '');
                filterBy2[colKey] = $(this).val();
            });

            this.populateReport();
        });


    }

    onSearch() {
        $('.pvtAxisLabel').find('input').each(function () {
            filterBy['filterCol'] = $(this).closest('.pvtAxisLabel').text();
            filterBy['filterValue'] = $(this).val();

            let colKey = $(this).closest('.pvtAxisLabel').text();
            colKey = colKey.replace('*', '');
            filterBy2[colKey] = $(this).val();
        });

        this.populateReport();
    };


    // Update Pivot.js table when pagination changes
    pageChange(event: PageEvent) {
        this.currentPage = event.pageIndex;
        this.itemsPerPage = event.pageSize;
        this.populateReport();
    };

    ngOnChanges(changes: { [propName: string]: SimpleChange }) {
       /* console.log('ngOnChanges');*/
        if (this.reportInputChanges(changes)) {
            // A different report (or year / category set) was loaded: clear the search
            // criteria and turn the Search toggle off so it does not carry over.
            filterBy2 = {};
            this.resetSearchToggle();
        }
        for (let prop in changes) {
            if (changes.hasOwnProperty(prop)) {
                reportData = JSON.parse(JSON.stringify(this.reportDataDto));
                this.populateReport();
            }
        }
    }

    reportInputChanges(changes) {
        let ret = false;
        let previousParams = changes['reportDataDto']['previousValue'];
        if (!previousParams)
            return true;

        let currentParams = changes['reportDataDto']['currentValue'];

        if (!this.isNullOrUndefined(currentParams)) {
            if (currentParams.reportTitle !== previousParams.reportTitle
                //    || currentParams.categorySets[0].organizationLevelCode !== previousParams.categorySets[0].organizationLevelCode
                || currentParams.reportYear !== previousParams.reportYear
                || currentParams.reportCategorySetCode !== previousParams.reportCategorySetCode
            ) {
                ret = true;
            }
        }
        return ret;
    }

    resetSearchToggle() {
        $('#searchTable').prop('checked', false);
        $('#resetFilter').hide();
        $('.search-container').hide();
    }

    isNullOrUndefined(value: any): boolean {
        return value === null || value === undefined;
    }

    ngAfterViewInit() {

        reportData = JSON.parse(JSON.stringify(this.reportDataDto));
    }

    onResetFilter() {

        filterBy2 = {};

        this.populateReport();
    }

    markSearchFields() {
        if ($('.pvtAxisLabel').length == 0) {
            window.setTimeout(() => { this.markSearchFields() }, 100);
        }
        else {
            $('.pvtAxisLabel').each((index, element) => {
                const text = element.innerHTML;
                if ($(element).find('.filter').length == 0) {
                    const searchField = this.renderer.createElement('div');
                    this.renderer.addClass(searchField, 'search-container');

                    const inputField = this.renderer.createElement('input');
                    this.renderer.setAttribute(inputField, 'type', 'text');
                    this.renderer.addClass(inputField, 'filter');
                    this.renderer.setAttribute(inputField, 'placeholder', text);

                    const button = this.renderer.createElement('button');
                    this.renderer.listen(button, 'click', this.onSearch.bind(this));
                    const icon = this.renderer.createElement('i');
                    this.renderer.addClass(icon, 'fa');
                    this.renderer.addClass(icon, 'fa-search');
                    this.renderer.appendChild(button, icon);

                    this.renderer.appendChild(searchField, inputField);
                    this.renderer.appendChild(searchField, button);
                    this.renderer.appendChild(element, searchField);

                    //    this.renderer.setStyle(this.renderer.selectRootElement('.pvtAxisLabel .filter'), 'width', '8em');
                }
            });
        }
    }

    restoreSearchFields() {
        this.markSearchFields();
        if ($('.pvtAxisLabel').length == 0) {
            window.setTimeout(this.restoreSearchFields, 100);
        }
        else {
            for (let key in filterBy2) {
                $('.pvtAxisLabel').each((index, element) => {
                    if (element.innerHTML.indexOf(key) > -1) {
                        $(element).find('input').val(filterBy2[key]);
                    }
                });
            }
        }

        if ($('#searchTable').prop("checked")) {
            $('#resetFilter').show();
            $('.search-container').show();
        }
        else {
            $('#resetFilter').hide();
            $('.search-container').hide();
        }
    }

    onToggleSearchFilter() {
        if ($('#searchTable').prop("checked")) {
            $('#resetFilter').show();
            $('.pvtAxisLabel .search-container').show();
        } else {
            $('#resetFilter').hide();
            $('.pvtAxisLabel .search-container').hide();
        }
        this.markSearchFields();

    }

    studentCount() {
        return function () {
            return {
                studentCount: 0,
                push: function (record) {

                    return this[studentCountColumn] = record[studentCountColumn];
                },
                value: function () {
                    return this[studentCountColumn];
                },
                format: function (x) {
                    //format with thousands separators
                    if (x == null || isNaN(x)) { return ''; }
                    const n = parseFloat(x);
                    return n.toLocaleString('en-US');
                },
                numInputs: 0
            };
        };
    }

    replaceCategoryOptionCodes() {
        let categoryOptionName: string = '';

        for (let i = 0; i < this.reportDataDto.categorySets[0].categoryOptions.length; i++) {
            let option: CategoryOptionDto = this.reportDataDto.categorySets[0].categoryOptions[i];
            option.categoryOptionCode = option.categoryOptionName;
        }

        return categoryOptionName;
    }

    populateReport() {
        const self = this;

        if (this.isNullOrUndefined(reportData) || Object.keys(reportData).length === 0)
            return;
        let derivers = $.pivotUtilities.derivers;
        let viewDef: any = JSON.parse(reportData.categorySets[0].viewDefinition);
        let rowDisplayFields: any = viewDef.rowFields;
        let columnDisplayFields: any = viewDef.columnFields;
        let derivedAttributes: any = {};

        const bindingAliases: Record<string, string[]> = {
            'staffcategoryid': ['k12staffclassification'],
            'k12staffclassification': ['staffcategoryid']
        };

        const getBindingKey = (row: any, binding: string) => {
            if (!row || !binding) {
                return binding;
            }

            if (row[binding] !== undefined) {
                return binding;
            }

            const normalizedBinding = binding.toString().toLowerCase();
            let resolved = Object.keys(row).find(k => k.toLowerCase() === normalizedBinding);
            if (resolved) {
                return resolved;
            }

            const aliases = bindingAliases[normalizedBinding] || [];
            for (const alias of aliases) {
                resolved = Object.keys(row).find(k => k.toLowerCase() === alias.toLowerCase());
                if (resolved) {
                    return resolved;
                }
            }

            return binding;
        };

        const getBindingValue = (row: any, binding: string) => {
            const key = getBindingKey(row, binding);
            const value = row && key ? row[key] : '';
            return (value ?? '').toString();
        };

        let uiData = reportData.data;

        uiData = JSON.parse(JSON.stringify(this.reportDataDto.data))
        if (uiData[0] !== undefined && uiData[0].parentOrganizationIdentifierSea !== undefined) {
            uiData = uiData
                .sort((a, b) => {
                    if (a.OrganizationName < b.OrganizationName) {
                        return -1;
                    }
                    if (a.OrganizationName > b.OrganizationName) {
                        return 1;
                    }

                    return 0;
                });
        }

        uiData = uiData
            .sort((a, b) => {
                const nameA = String(a.organizationName).toUpperCase(); // ignore upper and lowercase
                const nameB = String(b.organizationName).toUpperCase(); // ignore upper and lowercase
                if (nameA < nameB) {
                    //console.log('-1 : ' + nameA + ' , ' + nameB);
                    return -1;
                }
                if (nameA > nameB) {
                    //console.log('1 : ' + nameA + ' , ' + nameB);
                    return 1;
                }
                //console.log('0 : ' + nameA + ' , ' + nameB);
                return 0;
            })
            //.sort((a, b) => {
            //    if (a.OrganizationIdentifierSea < b.OrganizationIdentifierSea) {
            //        return -1;
            //    }
            //    if (a.OrganizationIdentifierSea > b.OrganizationIdentifierSea) {
            //        return 1;
            //    }
            //    return 0;
            //})
            .filter(d => {
                if (Object.keys(filterBy2).length === 0) { return true; }

                let matchFound = true;
                for (let i = 0; i < Object.keys(filterBy2).length; i++) {
                    if (filterBy2[Object.keys(filterBy2)[i]] != "") {
 
                        if (viewDef.fields.find(f => f.header === Object.keys(filterBy2)[i]) !== undefined) {
                            const dataValue = getBindingValue(d, viewDef.fields.find(f => f.header === Object.keys(filterBy2)[i]).binding);
                            const searchValue = filterBy2[Object.keys(filterBy2)[i]];

                            const categoryOption = reportData.categorySets[0].categoryOptions.find(o => (o.categoryOptionCode ?? '').toString().toLowerCase() == dataValue.toLowerCase());
                            let categoryOptionName = "";
                            if (categoryOption != undefined) {
                                categoryOptionName = (categoryOption.categoryOptionName ?? '').toString();
                            }

                            if (dataValue.toLowerCase().indexOf(searchValue.toLowerCase()) == -1 && categoryOptionName.toLowerCase().indexOf(searchValue.toLowerCase()) == -1) {
                                matchFound = false;
                                break;
                            }
                        }
                    }
                }
                return matchFound;
            });

        if (uiData.length > 0) {
            if (reportData.categorySets[0].organizationLevelCode.toLowerCase() == "sea") {
                this.paginator.disabled = true;
            }
            else {
                this.paginator.disabled = false;
                // Apply pagination
                let startIndex = this.currentPage * this.itemsPerPage;

                if (startIndex > 0) {
                    startIndex--; // This is necessary on any page past page 1 to accomodate 0-based indexes
                }

                let organizationCount = 0;
                let firstRecordIndex = -1;
                let currentOrganization = uiData[0].organizationIdentifierSea;

                for (let i = 0; i < uiData.length; i++) {
                    if (organizationCount == startIndex && firstRecordIndex == -1) { // For page 1
                        firstRecordIndex = i;
                    }
                    else if (i === 0 || currentOrganization !== uiData[i].organizationIdentifierSea) {
                        organizationCount++;
                    }

                    if (organizationCount == startIndex && firstRecordIndex == -1) { // For all other pages
                        firstRecordIndex = i;
                    }

                    currentOrganization = uiData[i].organizationIdentifierSea;

                    if (firstRecordIndex !== -1) {
                        break;
                    }
                }

                if (firstRecordIndex === -1) {
                    firstRecordIndex = 0;
                    this.currentPage = 0
                }
                let lastRecordIndex = -1;
                let organizationCounter = 0;
                currentOrganization = "";
                for (let i = firstRecordIndex; i < uiData.length; i++) {
                    if (currentOrganization !== uiData[i].organizationIdentifierSea) {
                        organizationCounter++;
                    }
                    currentOrganization = uiData[i].organizationIdentifierSea;

                    if (organizationCounter > this.itemsPerPage && lastRecordIndex == -1) {
                        lastRecordIndex = i;
                        break;
                    }
                    if (i == uiData.length - 1) {
                        lastRecordIndex = uiData.length;
                        break;
                    }
                }


                uiData = uiData.slice(firstRecordIndex, lastRecordIndex);
            }
        }

        // Update totalItems based on the total count of data
        this.paginator.length = new Set(this.reportDataDto.data.filter(d => {
            if (Object.keys(filterBy2).length === 0) { return true; }
            let matchFound = true;
            for (let i = 0; i < Object.keys(filterBy2).length; i++) {
                if (filterBy2[Object.keys(filterBy2)[i]] != "") {
                    if (viewDef.fields.find(f => f.header === Object.keys(filterBy2)[i]) !== undefined) {
                        const dataValue = getBindingValue(d, viewDef.fields.find(f => f.header === Object.keys(filterBy2)[i]).binding);
                        const searchValue = filterBy2[Object.keys(filterBy2)[i]];

                        const categoryOption = reportData.categorySets[0].categoryOptions.find(o => (o.categoryOptionName ?? '').toString().toLowerCase() === searchValue.toLowerCase());
                        let categoryOptionCode = "";
                        if (categoryOption != undefined) {
                            categoryOptionCode = (categoryOption.categoryOptionCode ?? '').toString();
                        }

                        if (dataValue.toLowerCase().indexOf(searchValue.toLowerCase()) === -1 && dataValue.toLowerCase() !== categoryOptionCode.toLowerCase()) {
                            matchFound = false;
                            break;
                        }
                    }
                }
            }
            return matchFound;
        }).map(item => item.organizationIdentifierSea)).size;

        rowDisplayFields.items.forEach(r => {
            viewDef.fields.forEach(f => {
                if (r === f.header) {
                    derivedAttributes[r] = function (mp) {
                        return getBindingValue(mp, f.binding);
                    }
                }
            });
        });

        columnDisplayFields.items.forEach(r => {
            viewDef.fields.forEach(f => {
                if (r === f.header) {
                    derivedAttributes[r] = function (mp) {
                        const value = getBindingValue(mp, f.binding);
                        return value != null ? value : 0;
                    }
                }
            });
        });

        derivedAttributes["organizationStateId"] = function (mp) {
            return mp["organizationIdentifierSea"];
        }

        reportData.categorySets[0].categories.forEach(c => {
            uiData.forEach(d => {
                viewDef.fields.forEach(f => {
                    if (c === f.header) {
                        reportData.categorySets[0].categoryOptions.forEach(o => {
                            const bindingKey = getBindingKey(d, f.binding);
                            if (this.normalizeReportValue(o.categoryOptionCode) === this.normalizeReportValue(getBindingValue(d, f.binding))) {
                                d[bindingKey] = o.categoryOptionName;
                            }
                        });
                    }
                });
            });
        });

        //find out the column of student count in the data dto.
        viewDef.fields.forEach(f => {
            //Could get 'Count' from valueFields	
            if ("Count" === f.header && f.aggregate == 1) {
                studentCountColumn = f.binding;
            }
        });

        let len = viewDef.columnFields.items.length;

        aggregateColumn = viewDef.columnFields.items[len - 1];

        function displayDebugInfo(e, value, filters, pivotData) {
            //let categorySetCode = reportData.categorySets[0].categorySetCode;
           /* console.log(reportData.data[0]);*/
            if (!reportData || !reportData.data || reportData.data.length === 0) {
                return;
            }

            const firstDataRow = reportData.data[0];
            let reportYear = reportData.reportYear;
            let reportLevel = firstDataRow.reportLevel;
            let categorySetCode = firstDataRow.categorySetCode;
            let reportCode = firstDataRow.reportCode;
            //  let headers = reportData.categorySets[0].categories;

            let bindings = ["k12StudentStudentIdentifierState"];
            let headers = ["Student Id"];

            if (firstDataRow.hasOwnProperty('staffCount')) {
                bindings = ["k12StaffStaffMemberIdentifierState"];
                headers = ["Staff Id"];
            }


            if (reportLevel == 'lea') {
                bindings.push('leaIdentifierSea');
                headers.push('LEA ID');
            }

            if (reportLevel == 'sch') {
                bindings.push('leaIdentifierSea');
                headers.push('LEA ID');

                bindings.push('schoolIdentifierSea');
                headers.push('School ID');
            }

            let selectedFilter = {}

          
            for (const key in filters) {
                if (filters.hasOwnProperty(key)) {
                    /*console.log('key is :' + key);*/
                    const column = viewDef.fields.find(f => f.header === key).binding;
                    if (column) {

                        if (column === 'organizationIdentifierSea') {

                            selectedFilter[column] = filters[key];
                        }
                        if (column === 'tableTypeAbbrv') {
                            //let col = e.srcElement.classList[2];

                            //let keys = String(pivotData.colKeys);
                            //let split_keys = keys.split(",");
                            //if (col === 'col0') {
                            //    selectedFilter[column] = split_keys[0];
                            //}
                            //else if (col === 'col1') {
                            //    selectedFilter[column] = split_keys[1];
                            //}

                            selectedFilter[column] = filters[key];

                            bindings.push(column);
                            headers.push(reportCode === '033' ? 'Data Group' : 'TableTypeAbbrv');
                        }
                        //if (column === 'gradelevel') {
                        //    let categoryOption = reportData.categorySets[0].categoryOptions.find(f => f.categoryOptionCode === filters[key]);
                        //    filters[key] = categoryOption.categoryOptionName;
                        //}

                        /*console.log('option is: ' + filters[key]);*/
                        let categoryOption = reportData.categorySets[0].categoryOptions.find(f => f.categoryOptionName === filters[key]);
                        if (categoryOption) {
                            selectedFilter[column] = categoryOption.categoryOptionCode;

                            // for displaying
                            bindings.push(column);
                            headers.push(categoryOption.categoryName);
                        }                        
                    }

                    let binding = viewDef.fields.find(item => item === key);
                    for (const k in binding) {
                        if (binding.hasOwnProperty(k)) {

                        }
                    }
                }
            }

            const countColumn = viewDef.fields.find(f => f.header === 'Count').binding;
            if (countColumn) {
                if (countColumn == 'staffFullTimeEquivalency') {
                    bindings.push('staffCount');
                    headers.push('Count'); }
                else {
                    bindings.push(countColumn);
                    headers.push('Count');
                }
            }

            const selectedFilterJson = JSON.stringify(selectedFilter);

            let data = {
                reportData: reportData,
                recordCount: value,
                filters: selectedFilterJson,
                reportYear: reportData.reportYear,
                reportLevel: firstDataRow.reportLevel,
                categorySetCode: firstDataRow.categorySetCode,
                reportCode: firstDataRow.reportCode,
                bindings: bindings,
                headers: headers
            };
            self.openDialog(data);

        }

        $("#container").pivotUI(uiData, {
            showUI: false,
            rows: viewDef.rowFields.items, cols: viewDef.columnFields.items,
            aggregators: {
                aggregateColumn: gstudentCount
            },
            derivedAttributes: derivedAttributes,
            rendererOptions: {
                table: {
                    rowTotals: false,
                    colTotals: false,
                    rendererName: "Table",
                    clickCallback: function (e, value, filters, pivotData) {
                        let names = [];
                        displayDebugInfo(e, value, filters, pivotData);
                        pivotData.forEachMatchingRecord(filters,
                            function (record) { names.push(record.Name); });
                    }
                }
            }
        },
            true
        );

        $.fn.textWidth = function (text, font) {
            if (!$.fn.textWidth.fakeEl) $.fn.textWidth.fakeEl = $('<span>').hide().appendTo(document.body);
            $.fn.textWidth.fakeEl.text(text || this.val() || this.text()).css('font', font || this.css('font'));
            return $.fn.textWidth.fakeEl.width();
        };


        this.restoreSearchFields();

        function relayoutGrid() {
            if ($('.pvtAxisLabel').length == 0) {
                window.setTimeout(relayoutGrid, 100);
            }
            else {
                $('.pvtAxisLabel').last().prop('colspan', 2);
                //remove the last cell on the tr due to the above change
                $('.pvtAxisLabel').last().next().remove();
            }
        }


        relayoutGrid();
    }
    exportToExcel(exportFile, exportReportCode: string = '') {
        this.self = this;
        if (Object.keys(reportData).length === 0)
            return;
        let derivers = $.pivotUtilities.derivers;
        let viewDef: any = JSON.parse(reportData.categorySets[0].viewDefinition);
        let rowDisplayFields: any = viewDef.rowFields;
        let columnDisplayFields: any = viewDef.columnFields;
        let derivedAttributes: any = {};

        rowDisplayFields.items.forEach(r => {
            viewDef.fields.forEach(f => {
                if (r === f.header) {
                    derivedAttributes[r] = function (mp) {
                        return mp[f.binding];
                    }
                }
            });
        });

        columnDisplayFields.items.forEach(r => {
            viewDef.fields.forEach(f => {
                if (r === f.header) {
                    derivedAttributes[r] = function (mp) {
                        return mp[f.binding] != null ? mp[f.binding] : 0;
                    }
                }
            });
        });

        derivedAttributes["organizationStateId"] = function (mp) {
            return mp["organizationIdentifierSea"];
        }

        reportData.categorySets[0].categories.forEach(c => {
            reportData.data.forEach(d => {
                viewDef.fields.forEach(f => {
                    if (c === f.header) {
                        reportData.categorySets[0].categoryOptions.forEach(o => {
                            if (this.normalizeReportValue(o.categoryOptionCode) === this.normalizeReportValue(d[f.binding])) {
                                d[f.binding] = o.categoryOptionName;
                            }
                        });
                    }
                });
            });
        });

        //find out the column of student count in the data dto.
        viewDef.fields.forEach(f => {
            //Could get 'Count' from valueFields	
            if ("Count" === f.header && f.aggregate == 1) {
                studentCountColumn = f.binding;
            }
        });

        let len = viewDef.columnFields.items.length;

        aggregateColumn = viewDef.columnFields.items[len - 1];


        $("#containerExport").pivotUI(reportData.data, {
            showUI: false,
            rows: viewDef.rowFields.items, cols: viewDef.columnFields.items,
            aggregators: {
                aggregateColumn: gstudentCount
            },
            filter: function (rowObj) {
                for (let key in filterBy2) {
                    if (rowObj[key] === undefined || rowObj[key].indexOf(filterBy2[key]) < 0)
                        return false;
                }

                return true;
            },
            derivedAttributes: derivedAttributes,
            rendererOptions: {
                table: {
                    rowTotals: false,
                    colTotals: false,
                    rendererName: "Table",
                    clickCallback: function (e, value, filters, pivotData) {
                        let names = [];
                        pivotData.forEachMatchingRecord(filters,
                            function (record) { names.push(record.Name); });
                    }
                }
            },
            onRefresh: function (config) {
                const html = $("#containerExport").html();
                const table = document.getElementsByClassName('pvtTable');
                const colLength = $('#containerExport .pvtTable thead').find('tr:nth-child(1)').children().length;
                $('#containerExport .pvtTable thead').prepend('<tr><td></td></tr><tr><td></td></tr><tr><td></td></tr><tr><td></td></tr>');

                //Add more rows above, have to change tr:nth-child(5)
                let firstEmptyCellSpan = $('#containerExport .pvtTable thead tr:last th').length - 2;
                // The colspan for the first empty cell in the header
                $('#containerExport .pvtTable thead').find('tr:nth-child(5)').find('th:first').prop('colspan', firstEmptyCellSpan);
                $('#containerExport .pvtTable thead').find('tr:nth-child(3)').find('th:first').prop('background-color', 'red');
                $("#containerExport .pvtTable .pvtRowLabel").prop('colspan', '1');
                let start = Date.now();
                const wb = XLSX.utils.table_to_book(table[1], { sheet: 'Generate Report' });

                //    const wb = XLSX.utils.table_to_book(table, { sheet: 'StyledSheet' });

                let count = $('#containerExport .pvtTable tr').length;
/*                console.log(count)*/
                //pvtAxisLabel
                $('#containerExport .pvtTable th').css('color', 'red');
                const ws = wb.Sheets['Generate Report'];

                //Set Column width
                let wscols = [
                    { wpx: 100 },
                    { wpx: 70 }
                ];

                //Report names no longer always carry a "005:" prefix, so prefer the code passed in by the caller
                const reportCaption = $('.generate-app-report__title').text();
                let index = reportCaption.indexOf(':');
                let reportCode = exportReportCode || reportCaption.substring(0, index);

                let colWidth = 150;
                const category = $('.generate-app-pivotgrid__categoryset-definition span').html();


                //Column C
                if (reportCode.toLowerCase() == "002") {
                    if (category.toLowerCase() == "category set a" || category.toLowerCase() == "category set b" || category.toLowerCase() == "category set c"
                        || category.toLowerCase() == "category set d") {
                        colWidth = 220;
                    }
                }
                else if (reportCode.toLowerCase() == "009") {
                    if (category.toLowerCase() == "category set a") {
                        colWidth = 220;
                    }
                }
                else if (reportCode.toLowerCase() == "089") {
                    if (category.toLowerCase() == "category set a" || category.toLowerCase() == "category set b") {
                        colWidth = 220;
                    } else if (category.toLowerCase() == "category set c" || category.toLowerCase() == "category set d") {
                        colWidth = 250;
                    }
                }
                wscols.push({ wpx: colWidth });


                if (firstEmptyCellSpan > 2) {
                    if (reportCode.toLowerCase() == "175" || reportCode.toLowerCase() == "178") {
                        //Starting from Column A
                        wscols = [
                            { wpx: 120 },
                            { wpx: 70 },
                            { wpx: 110 },
                        ];
                        if (category.toLowerCase() == "category set a" || category.toLowerCase() == "category set b" || category.toLowerCase() == "category set c"
                            || category.toLowerCase() == "category set d" || category.toLowerCase() == "category set e" || category.toLowerCase() == "category set f" || category.toLowerCase() == "category set g"
                            || category.toLowerCase() == "category set h") {
                            wscols.push({ wpx: 150 });
                            wscols.push({ wpx: 300 }); //Column E
                        } else if (category.toLowerCase() == "category set i") {
                            wscols.push({ wpx: 200 });
                            wscols.push({ wpx: 300 }); //Column E
                        } else if (category.toLowerCase() == "category set j") {
                            wscols.push({ wpx: 200 });
                            wscols.push({ wpx: 180 }); //Column E
                        } else {
                            wscols.push({ wpx: 180 }); //Column D
                        }
                    }
                    else if (reportCode.toLowerCase() == "179") {
                        //Starting from Column A
                        wscols = [
                            { wpx: 120 },
                            { wpx: 70 },
                            { wpx: 110 },
                        ];
                        if (category.toLowerCase() == "category set a") {
                            wscols.push({ wpx: 150 });
                            wscols.push({ wpx: 200 }); //Column E
                        } else if (category.toLowerCase() == "category set b" || category.toLowerCase() == "category set c"
                            || category.toLowerCase() == "category set d" || category.toLowerCase() == "category set f" || category.toLowerCase() == "category set g"
                            || category.toLowerCase() == "category set h") {
                            wscols.push({ wpx: 150 });
                            wscols.push({ wpx: 175 }); //Column E
                        } else if (category.toLowerCase() == "category set e") {
                            wscols.push({ wpx: 150 });
                            wscols.push({ wpx: 225 }); //Column E
                        }
                        else if (category.toLowerCase() == "category set i") {
                            wscols.push({ wpx: 210 });
                            wscols.push({ wpx: 190 }); //Column E
                        } else if (category.toLowerCase() == "category set j") {
                            wscols.push({ wpx: 200 });
                            wscols.push({ wpx: 180 }); //Column E
                        } else {
                            wscols.push({ wpx: 180 }); //Column D
                        }
                    }
                    else if (reportCode.toLowerCase() == "185") {
                        wscols.push({ wpx: 200 }); //Column D
                        if (category.toLowerCase() == "category set j")
                            wscols.push({ wpx: 180 });// Column E
                    }
                    else if (reportCode.toLowerCase() == "188") {
                        if (category.toLowerCase() == "subtotal 1")
                            wscols.push({ wpx: 325 }); //Column D
                        else
                            wscols.push({ wpx: 200 }); //Column D

                        if (category.toLowerCase() == "category set j")
                            wscols.push({ wpx: 180 });// Column E
                    }
                    else if (reportCode.toLowerCase() == "189") {
                        //  wscols.push({ wpx: 200 }); //Column D
                        if (category.toLowerCase() == "category set b" || category.toLowerCase() == "category set c" || category.toLowerCase() == "category set d" || category.toLowerCase() == "category set f")
                            wscols.push({ wpx: 150 });// Column D
                        //else if (category.toLowerCase() == "category set b")
                        //    wscols.push({ wpx: 220 });// Column D
                    }
                    else {
                        wscols.push({ wpx: 300 });
                    }
                }
                ws['!cols'] = wscols;


                //Set data columns
                let dataColumnNumber = $('#containerExport .pvtTable thead tr:last').prev().find('.pvtColLabel').length;
                if ((reportCode.toLowerCase() == "175" || reportCode.toLowerCase() == "178" || reportCode.toLowerCase() == "179") && category.toLowerCase() == "category set j") {
                    for (let i = 0; i <= dataColumnNumber; i++) {
                        ws['!cols'].push({ wpx: 200 })
                    }
                }
                else if (reportCode.toLowerCase() == "178" && category.toLowerCase() == "category set j") {
                    for (let i = 0; i <= dataColumnNumber; i++) {
                        ws['!cols'].push({ wpx: 200 })
                    }
                }
                else if (reportCode.toLowerCase() == "185") {
                    let dataCol = 200;
                    if (category.toLowerCase() == "category set j" || category.toLowerCase() == "subtotal 1")
                        dataCol = 100;

                    for (let i = 0; i <= dataColumnNumber; i++) {
                        ws['!cols'].push({ wpx: dataCol })
                    }
                }
                else if (reportCode.toLowerCase() == "188") {
                    let dataCol = 200;
                    if (category.toLowerCase() == "category set j" || category.toLowerCase() == "subtotal 1")
                        dataCol = 100;

                    for (let i = 0; i <= dataColumnNumber; i++) {
                        ws['!cols'].push({ wpx: dataCol })
                    }
                }
                else if (reportCode.toLowerCase() == "189") {
                    let dataCol = 200;
                    if (category.toLowerCase() == "subtotal 1")
                        dataCol = 150;

                    for (let i = 0; i <= dataColumnNumber; i++) {
                        ws['!cols'].push({ wpx: dataCol })
                    }
                }
                else {
                    if ($('#containerExport .pvtTable .pvtColLabel').closest('tr').length == 1) {

                        for (let i = 0; i <= dataColumnNumber; i++) {
                            const len = $('#containerExport .pvtTable .pvtColLabel').eq(i).text().length;
                            if (len >= 13) {
                                ws['!cols'].push({ wpx: 125 })
                            } else {
                                ws['!cols'].push({ wpx: 85 })
                            }
                        }
                    } else if ($('#containerExport .pvtTable .pvtColLabel').length >= 2) {
                        dataColumnNumber = $("#containerExport .pvtTable .pvtAxisLabel").closest("tr").eq(1).find('.pvtColLabel').length;
                        for (let i = 0; i <= dataColumnNumber; i++) {
                            const len = $("#containerExport .pvtTable .pvtAxisLabel").closest("tr").eq(1).find('.pvtColLabel').eq(i).text().length;
                            if (len >= 13) {
                                ws['!cols'].push({ wpx: 160 })
                            }
                            else {
                                ws['!cols'].push({ wpx: 85 })
                            }

                        }
                    }
                }


                //Set row height
                let wsrows = [
                    { hpx: 25 }, // row 1 sets to the height in pixels
                    { hpx: 20 },
                    { hpx: 20 },
                    { hpx: 20 },
                ];

                ws['!rows'] = wsrows; // ws - worksheet
                let headerRowLength = $('#containerExport .pvtTable thead tr').length - 4; //4 is caption rows
                for (let i = 0; i < headerRowLength; i++) {
                    ws['!rows'].push({ hpx: 35 });
                }

                //Set all data row height
                let dataRowLength = $('#containerExport .pvtTable tbody tr').length;
                for (let i = 0; i <= dataRowLength; i++) {
                    if (reportCode.toLowerCase() == "175" || reportCode.toLowerCase() == "178") {
                        ws['!rows'].push({ hpx: 45 });
                    } else if (reportCode.toLowerCase() == "179") {
                        if (category.toLowerCase() == "subtotal 1")
                            ws['!rows'].push({ hpx: 45 });
                    }

                    else {
                        if (dataRowLength <= 2)
                            ws['!rows'].push({ hpx: 40 });
                        else
                            ws['!rows'].push({ hpx: 30 });
                    }

                }

                //005 category option names (e.g. interim removal reasons) are too long for fixed widths
                if (reportCode.toLowerCase() == "005") {
                    autoFitWorksheet(ws, 4); //4 is caption rows
                }
                //first row e.g. A1:AB12
                const ref = ws["!fullref"];

                const range = XLSX.utils.decode_range(ws['!ref']);
                //0 index based
                let colTotal = range.e.c;
                let rowTotal = range.e.r;
                //search worksheet ws with the cell type of 's'

                //pvtAxisLabel with darker
                let pvtAxisLabels = [];
                //$('#containerExport .pvtAxisLabel').each(function (index, element) {
                //    pvtAxisLabels.push(element.getInnerHTML());
                //});

                let pvtRowLabels = [];
                //$('#containerExport .pvtRowLabel').each(function (index, element) {
                //    pvtRowLabels.push(element.getInnerHTML());
                //});

                start = Date.now();
                colTotal = 3;

                const titleColSpan = 12;
                let new_headers = [];

                for (let i = 0; i <= 2; i++) {
                    new_headers.push('');
                }



                new_headers.push($('.generate-app-report__title').text());

                if (ws["!merges"] !== undefined) {
                    ws["!merges"].push({ s: { r: 0, c: 3 }, e: { r: 0, c: titleColSpan } });
                }

                XLSX.utils.sheet_add_aoa(ws, [new_headers],
                    { skipHeader: true, origin: "A1" });
                ws['D1'].s = { font: { bold: true, sz: 14 }, alignment: { horizontal: 'center', vertical: 'center' } };

                new_headers = [];
                //for loop to add the new headers to the worksheet
                for (let i = 0; i <= 2; i++) {
                    new_headers.push('');
                }

                let caption2 = '';
                $('.generate-app-pivotgrid__categoryset-definition').find('span').each(function (idx) {
                    if ($.trim($(this).text()) !== ",")
                        caption2 += $(this).text();
                });
                new_headers.push(caption2);

                if (ws["!merges"] !== undefined) {
                    ws["!merges"].push({ s: { r: 1, c: 3 }, e: { r: 1, c: titleColSpan } });
                }

                XLSX.utils.sheet_add_aoa(ws, [new_headers],
                    { skipHeader: true, origin: "A2" });
                ws['D2'].s = { font: { bold: false }, alignment: { horizontal: 'center', vertical: 'center' } };

                ////generate-app-pivotgrid__total
                new_headers = [];
                //for loop to add the new headers to the worksheet
                for (let i = 0; i <= 2; i++) {
                    new_headers.push('');
                }

                new_headers.push($('.generate-app-pivotgrid__total').text());
                if (ws["!merges"] !== undefined) {
                    ws["!merges"].push({ s: { r: 2, c: 3 }, e: { r: 2, c: titleColSpan } });
                }

                XLSX.utils.sheet_add_aoa(ws, [new_headers],
                    { skipHeader: true, origin: "A3" });
                ws['D3'].s = { font: { bold: true }, alignment: { horizontal: 'center', vertical: 'center' } };



                //ws['C4'].s = {
                //    font: { bold: true, color: { rgb: '000000' } }
                //};
                //lighter: #e6eeee
                //      ws['A4'].s = { font: { italic: true }, fill: { fgColor: { rgb: 'ff0000' } }, alignment: { horizontal: 'center' } };
                //{compression:true}
                //  let newCell = { t: 's', v: '' };
                // File in the blank cell on pvtAxisLabel
                ws['A5'] = { t: 's', v: '' };
                ws['A5'].t = 's';
                ws['A5'].s = { font: { italic: true }, fill: { fgColor: { rgb: 'cfd6d6' } }, alignment: { horizontal: 'center' } };

                //  let newCell = { t: 's', v: '' };
                //  ws['C3'] = { t: 's', v: '' };
                //     ws["!merges"].push({ s: { r: 2, c: 3 }, e: { r: 2, c: 2 }});
                XLSX.writeFile(wb, exportFile);

                $("#containerExport").html('');
            },
            //Utility function
            getColumnQidth: function (columnVal) {
                const arr = columnVal.split(' ');
                const longest = arr.reduce(
                    function (a, b) {
                        return a.length > b.length ? a : b;
                    }
                );

                return longest ? longest.length : 0;
            },
            columnToLetter: function (column) {
                let temp, letter = '';
                while (column > 0) {
                    temp = (column - 1) % 26;
                    letter = String.fromCharCode(temp + 65) + letter;
                    column = (column - temp - 1) / 26;
                }

                return letter;
            }
        },
            true
        );

        $.fn.textWidth = function (text, font) {
            if (!$.fn.textWidth.fakeEl) $.fn.textWidth.fakeEl = $('<span>').hide().appendTo(document.body);
            $.fn.textWidth.fakeEl.text(text || this.val() || this.text()).css('font', font || this.css('font'));
            return $.fn.textWidth.fakeEl.width();
        };

        function markSearchFields() {
            if ($('.pvtAxisLabel').length == 0) {
                window.setTimeout(markSearchFields, 100);
            }
            else {
                $('.pvtAxisLabel').each(function () {
                    let text = $(this).html();
                    text = '';
                    if ($(this).find('.filter').length == 0) {
                        let searchField = "<div class='search-container' style='display:none;'>";
                        searchField = searchField + "<input type='text' class='filter' value='' placeholder='" + text + "' />";
                        searchField = searchField + "<button type='button' id='btnSearch' ><i class='fa fa-search' (click)='onSearch()'></i></button>";
                        searchField = searchField + "</div>";
                        $(this).append(searchField);

                        $(this).find('.filter').css('width', '8em');
                    }
                });
            }
        }

        markSearchFields();

        function restoreSearchFields() {
            if ($('.pvtAxisLabel').length == 0) {
                window.setTimeout(restoreSearchFields, 100);
            }
            else {
                for (let key in filterBy2) {
                    $('.pvtAxisLabel').each(function () {
                        let text = $(this).html();
                        if ($(this).html().indexOf(key) > -1) {
                            $(this).find('input').val(filterBy2[key]);
                        }
                    });
                }
            }

            if ($('#searchTable').prop("checked")) {
                $('#resetFilter').show();
                $('.pvtAxisLabel .search-container').show();
            }
        }

        restoreSearchFields();

        function relayoutGrid() {
            if ($('.pvtAxisLabel').length == 0) {
                window.setTimeout(relayoutGrid, 100);
            }
            else {
                $('.pvtAxisLabel').last().prop('colspan', 2);
                //remove the last cell on the tr due to the above change
                $('.pvtAxisLabel').last().next().remove();
            }
        }


        relayoutGrid();
    }
    exportToExcel2() {

        if (Object.keys(reportData).length === 0)
            return;
        let derivers = $.pivotUtilities.derivers;
        let viewDef: any = JSON.parse(reportData.categorySets[0].viewDefinition);
        let rowDisplayFields: any = viewDef.rowFields;
        let columnDisplayFields: any = viewDef.columnFields;
        let derivedAttributes: any = {};

        rowDisplayFields.items.forEach(r => {
            viewDef.fields.forEach(f => {
                if (r === f.header) {
                    derivedAttributes[r] = function (mp) {
                        return mp[f.binding];
                    }
                }
            });
        });

        columnDisplayFields.items.forEach(r => {
            viewDef.fields.forEach(f => {
                if (r === f.header) {
                    derivedAttributes[r] = function (mp) {
                        return mp[f.binding] != null ? mp[f.binding] : 0;
                    }
                }
            });
        });

        derivedAttributes["organizationStateId"] = function (mp) {
            return mp["organizationIdentifierSea"];
        }

        reportData.categorySets[0].categories.forEach(c => {
            reportData.data.forEach(d => {
                viewDef.fields.forEach(f => {
                    if (c === f.header) {
                        reportData.categorySets[0].categoryOptions.forEach(o => {
                            if (this.normalizeReportValue(o.categoryOptionCode) === this.normalizeReportValue(d[f.binding])) {
                                d[f.binding] = o.categoryOptionName;
                            }
                        });
                    }
                });
            });
        });

        //find out the column of student count in the data dto.
        viewDef.fields.forEach(f => {
            //Could get 'Count' from valueFields	
            if ("Count" === f.header && f.aggregate == 1) {
                studentCountColumn = f.binding;
            }
        });

        let len = viewDef.columnFields.items.length;

        aggregateColumn = viewDef.columnFields.items[len - 1];


        $("#containerExport").pivotUI(reportData.data, {
            showUI: false,
            rows: viewDef.rowFields.items, cols: viewDef.columnFields.items,
            aggregators: {
                aggregateColumn: gstudentCount
            },
            filter: function (rowObj) {
                for (let key in filterBy2) {
                    if (rowObj[key] === undefined || rowObj[key].indexOf(filterBy2[key]) < 0)
                        return false;
                }

                return true;
            },
            derivedAttributes: derivedAttributes,
            rendererOptions: {
                table: {
                    rowTotals: false,
                    colTotals: false,
                    rendererName: "Table",
                    clickCallback: function (e, value, filters, pivotData) {
                        let names = [];
                        pivotData.forEachMatchingRecord(filters,
                            function (record) { names.push(record.Name); });
                    }
                }
            },
            onRefresh: function (config) {
                /*console.log('completed-onrefresh');*/
                let html = $("#containerExport").html();
                const table = document.getElementsByClassName('pvtTable');
                $('#containerExport .pvtTable thead').prepend('<tr><td>n1</td></tr><tr><td>n2</td></tr>');

                $("#containerExport .pvtTable tr:first th:first").text('empty');
                $("#containerExport .pvtTable tr:first th:first").prop('class', 'pvtAxisLabel');

                $('#containerExport .pvtTable thead tr:first th:first')
                $(table).find('.pvtTable thead').find('tr:nth-child(3)').find('th:first').prop('colspan', '2');
                const wb = XLSX.utils.table_to_book(table[1], { sheet: 'StyledSheet' });

                let count = $('#containerExport .pvtTable tr').length;

                $('#containerExport .pvtTable th').css('color', 'red');
                const ws = wb.Sheets['StyledSheet'];

                let wscols = [
                    { wch: 150 },
                    { wch: 70 },
                    { wch: 200 },
                    //{ wch: 200 },
                    //{ wch: 200 },
                    //{ wch: 200 },
                    //{ wch: 200 },
                    //{ wch: 200 },
                    //{ wch: 200 }
                ];

                //    ws['!cols'] = wscols;
                ws['!cols'] = [{ width: 20 }, { width: 10 }, { width: 35 }];

                let wsrows = [
                    { hpt: 12 }, // row 1 sets to the height of 12 in points
                    { hpx: 160 }, // row 2 sets to the height of 16 in pixels
                    { hpx: 160 }, // row 2 sets to the height of 16 in pixels
                    { hpx: 160 }, // row 2 sets to the height of 16 in pixels
                    { hpx: 160 }, // row 2 sets to the height of 16 in pixels
                    { hpx: 160 }, // row 2 sets to the height of 16 in pixels
                    { hpx: 160 } // row 2 sets to the height of 16 in pixels
                ];

                //   ws['!rows'] = wsrows; // ws - worksheet
                //   ws['!rows'] = [{ height: 200 }, { height: 200 }, { height: 150 }];

                //first row e.g. A1:AB12
                let ref = ws["!fullref"];
                /*console.log(ref);*/

                let range = XLSX.utils.decode_range(ws['!ref']);
                //0 index based
                let colTotal = range.e.c;
                let rowTotal = range.e.r;

                //pvtAxisLabel with darker
                let pvtAxisLabels = [];
                //$('#containerExport .pvtAxisLabel').each(function (index, element) {
                //    pvtAxisLabels.push(element.getInnerHTML());
                //});

                let pvtRowLabels = [];
                //$('#containerExport .pvtRowLabel').each(function (index, element) {
                //    pvtRowLabels.push(element.getInnerHTML());
                //});

                rowTotal = 3;
                let new_headers = ["S", "h", "e", "e", "t", "J", "S"];
                XLSX.utils.sheet_add_aoa(ws, [new_headers],
                    { skipHeader: true, origin: "A1" });

                //pvtColLabel with lighter, center
                //pvtRowLabel with lighter, left

                XLSX.writeFile(wb, 'styledData.xlsx');

                $("#containerExport").html('');
            },
            //Utility function
            columnToLetter: function (column) {
                let temp, letter = '';
                while (column > 0) {
                    temp = (column - 1) % 26;
                    letter = String.fromCharCode(temp + 65) + letter;
                    column = (column - temp - 1) / 26;
                }

                return letter;
            }
        },
            true
        );

        $.fn.textWidth = function (text, font) {
            if (!$.fn.textWidth.fakeEl) $.fn.textWidth.fakeEl = $('<span>').hide().appendTo(document.body);
            $.fn.textWidth.fakeEl.text(text || this.val() || this.text()).css('font', font || this.css('font'));
            return $.fn.textWidth.fakeEl.width();
        };

        function markSearchFields() {
            if ($('.pvtAxisLabel').length == 0) {
                window.setTimeout(markSearchFields, 100);
            }
            else {
                $('.pvtAxisLabel').each(function () {
                    let text = $(this).html();
                    text = '';
                    //       let width = $(this).textWidth(text, $(this).css('font'));
                    if ($(this).find('.filter').length == 0) {
                        let searchField = "<div class='search-container' style='display:none;'>";
                        searchField = searchField + "<input type='text' class='filter' value='' placeholder='" + text + "' />";
                        searchField = searchField + "<button type='button' id='btnSearch' ><i class='fa fa-search' (click)='onSearch()'></i></button>";
                        searchField = searchField + "</div>";
                        $(this).append(searchField);

                        $(this).find('.filter').css('width', '8em');
                    }
                });
            }
        }

        markSearchFields();

        function restoreSearchFields() {
            if ($('.pvtAxisLabel').length == 0) {
                window.setTimeout(restoreSearchFields, 100);
            }
            else {
                for (let key in filterBy2) {
                    $('.pvtAxisLabel').each(function () {
                        let text = $(this).html();
                        if ($(this).html().indexOf(key) > -1) {
                            $(this).find('input').val(filterBy2[key]);
                        }
                    });
                }
            }

            if ($('#searchTable').prop("checked")) {
                $('#resetFilter').show();
                $('.pvtAxisLabel .search-container').show();
            }
        }

        restoreSearchFields();

        function relayoutGrid() {
            if ($('.pvtAxisLabel').length == 0) {
                window.setTimeout(relayoutGrid, 100);
            }
            else {
                $('.pvtAxisLabel').last().prop('colspan', 2);
                //remove the last cell on the tr due to the above change
                $('.pvtAxisLabel').last().next().remove();
            }
        }


        relayoutGrid();
    }
}
