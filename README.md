# FitLog

![I got this](/027.gif)


## Table of Contents

- [Repo Structure](#repo-structure)
- [Build the app](#build-the-app)
  - [Build the app for developers](#build-the-app-for-developers)
- [Extract data from Sports Tracker](#extract-data-from-sports-tracker)

## Repo Structure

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


## Extract data from Sports Tracker

Initial setup (install dependencies):
```bash
cd sports_tracker_extractor
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
playwright install chromium
```


Run the extraction and compilation:
```bash
python main.py --both
```

If you don't want to run the extraction and compilation together, you are free to change the flag `--both`, ot either `--extract` or `--compile`.

There are also these additional flags:
- `--data-dir <dir>`: where GPX files are saved and read (default data)
- `--output <file>`: name of the compiled JSON (default workouts_import.json)
