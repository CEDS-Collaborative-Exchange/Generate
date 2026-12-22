---
description: >-
  This documentation outlines the configuration steps required to enable the new
  Metadata Process in Generate using the EDFacts Metadata Repository (EMDR) API.
---

# Configuring Metadata Updates

The metadata update runs in the Generate Background application, so the settings below are adjusted in its `appsettings.json` file. The folder for the file-based update must also be on the Background server.

***

### **Metadata Update Using Web Service API**

To configure metadata updates via the EMDR Web Service API, modify the following settings in the `appsettings.json` file:

1.  **useWSforFSMetaUpd**: Set this to `"true"` to use the web service for metadata updates. If the server does not have an internet connection, set this to `"false"` to avoid attempting a web service connection.

    ```json
    "useWSforFSMetaUpd": "true"
    ```
2.  **fsWSURL**: If the web service is being used for metadata updates, set this to the base URL of the web service, ending in a slash. Generate adds the request for each data set and school year itself.

    ```json
    "fsWSURL": "https://w1st3s2lpd.execute-api.us-east-1.amazonaws.com/api/"
    ```

***

### **Metadata Update Using Files Stored on the Server**

If metadata updates are performed using files stored on the server, set **useWSforFSMetaUpd** to `"false"` and configure the following settings. Generate reads the school year from the files, so the folder should hold one school year's package for each data set:

1.  **fsMetaFileLoc**: Set this to the directory path where the metadata file is stored.

    ```json
    "fsMetaFileLoc": "<Your Metadata File Location>"
    ```
2.  **fsMetaESSDetailFileName**: Specify the file name of the ESS metadata.

    ```json
    "fsMetaESSDetailFileName": "<Your ESS Metadata File Name>"
    ```
3.  **fsMetaCHRDetailFileName**: Specify the file name of the Charter metadata.

    ```json
    "fsMetaCHRDetailFileName": "<Your Charter Metadata File Name>"
    ```
4.  **fsMetaESSLayoutFileName**: Specify the file name for the ESS layout.

    ```json
    "fsMetaESSLayoutFileName": "<Your ESS Layout File Name>"
    ```
5.  **fsMetaCHRLayoutFileName**: Specify the file name for the Charter layout.

    ```json
    "fsMetaCHRLayoutFileName": "<Your Charter Layout File Name>"
    ```

***

### Refreshing Metadata

To refresh metadata directly from the Generate UI, follow these quick steps:

1. Navigate to the gear icon in the top-right corner of the screen.
2. Select "Metadata" from the dropdown menu.
3. Click on the **Refresh Metadata** button to initiate the update.

The update is queued in the Generate Background application and the page shows its progress, so you can leave the page while it runs. Only one update runs at a time; a second one waits for the first. If the Background application stops part way through, the update's changes are rolled back and the page shows the update as interrupted once the application restarts.

For more in-depth instructions, refer to the full metadata management guide.

{% content-ref url="../../user-guide/settings/metadata.md" %}
[metadata.md](../../user-guide/settings/metadata.md)
{% endcontent-ref %}
