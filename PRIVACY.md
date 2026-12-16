# PhotoSift privacy

PhotoSift does not require an account, run advertisements or upload your library to a server. The release Android manifest removes Internet access. Classification and document detection run locally, using bundled ML Kit on Android and Vision on iOS. The app keeps a document flag and discards recognized text.

The app reads authorized images, filenames, albums and metadata. A local SQLite database stores identifiers, source guesses, image measurements and hashes, favorites, labels, lock preferences, and review state. These may persist after access changes. Photo providers and sharing can create cached files. Device backups may include app data depending on your platform and settings. Uninstalling generally removes local organization. It does not undo system library changes.

Biometric verification uses the operating system. PhotoSift receives a result, never your biometric template. The app lock gates the PhotoSift interface only. Other gallery apps, system previews and unencrypted local storage are outside that protection.

Sharing sends selected files, possibly including location metadata, to the destination you choose. Operating system sync can propagate library changes to cloud storage and other devices. Change library access in your device settings. Use the project’s private security reporting channel for privacy issues.
