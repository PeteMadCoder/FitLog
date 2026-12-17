# FitLog

![I got this](/027.gif)


## Table of Contents

## Repo structure

This is the repo structure:
- **docs/**: repository documentation
- **fitlog_app**: flutter source code
- **sports_tracker_extractor/**: script to export data from Sports Tracker and compile it into a JSON file compatible with the application developed


## Build the app

In order to build the app run the following commands:
```bash
cd fitlog_app
flutter build apk
```


### Build the app for developers

In order to build the app for the developers (allows to see errors better), use the following commands:
```bash
cd fitlog_app
flutter build apk --dart-define=FITLOG_DEV_MODE=true
```
