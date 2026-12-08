import { Injectable } from '@angular/core';
import { catchError, map, tap, of } from 'rxjs';
import { BaseService } from '../base.service';
import { HttpClient } from '@angular/common/http';
import { MetadataStatus } from '../../models/app/metadataStatus';

@Injectable()
export class FSMetadataUpdate extends BaseService {

    private _apiUrl = 'api/app/fsmetadata';

    constructor(private http: HttpClient) {
        super();
    }

    callFSMetaServc(SchYear) {

        console.log('SchYear -' + SchYear);

        let url = this._apiUrl + '/fsservc/' + SchYear;
  
        return this.http.get(url, { observe: 'response' })
            .pipe(
                map(resp => {
                    return resp.body['successMessage'];
                    }),
                    tap(resp => {
                        this.log(`callFSMetaServc`);
                    }),
                    catchError(this.handleError)  
              );

    }

    getMetadataStatus() {

        let url = this._apiUrl + '/getMetadataStatus';

        return this.http.get<MetadataStatus[]>(url, { observe: 'response' })
            .pipe(
                map(resp => {
                    return resp.body;
                }),
                tap(resp => {
                    this.log(`getMetadataStatus`);
                }),
                // Status is informational on report pages - log the failure and return an empty list
                // so callers (including report-page forkJoins) keep working instead of failing outright
                catchError(err => {
                    this.handleError(err);
                    return of([] as MetadataStatus[]);
                })
            );

    }

    getlatestSYs() {
        let url = this._apiUrl + '/getlatestSYs';

        return this.http.get<string[]>(url, { observe: 'response' })
            .pipe(
                map(resp => {
                    return resp.body;
                }),
                tap(resp => {
                    this.log(`getlatestSYs`);
                }),
                catchError(this.handleError)
            );

    }

    getFlag() {
        let url = this._apiUrl + '/getMetaUplFlag';

        return this.http.get(url, { observe: 'response' })
            .pipe(
                map(resp => {
                    return resp.body;
                }),
                tap(resp => {
                    this.log(`getMetaUplFlag`);
                }),
                catchError(this.handleError)
            );

    }


}
